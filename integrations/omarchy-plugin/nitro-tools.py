#!/usr/bin/env python3
"""The panel's smaller tools. No root. Always answers one line of JSON.

    nitro-tools.py settings            what is saved, and the night light now
                   set KEY JSON        save one setting
                   night on|off|0-100  Bluelight Shield, and how strong
                   screen              60 Hz on battery, if that is on
                   start               at login: night light and screen
                   checkup             battery, storage, memory and system
                   cleanup [ID...]     list what can go, or clear those
                   updates             what Omarchy has to update

Settings live in ~/.config/nitrarchy/settings.json. Cleanup only knows the
caches in CACHES, which programs build again by themselves; it never touches
the trash or any other file.
"""
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import time

HOME = os.path.expanduser("~")
CONFIG = os.environ.get("XDG_CONFIG_HOME") or HOME + "/.config"
STATE = os.environ.get("XDG_STATE_HOME") or HOME + "/.local/state"
CACHE = os.environ.get("XDG_CACHE_HOME") or HOME + "/.cache"
ROOT = os.environ.get("NITRO_SYSROOT", "")
SETTINGS = CONFIG + "/nitrarchy/settings.json"
RATES = STATE + "/nitrarchy/screen-rate.json"

DEFAULTS = {
    "modeKey": "cycle",  # or "turbo"
    "night": False,
    "nightLevel": 60,
    "powerSaver": False,
    "profiles": [{"name": "Daily Use", "mode": "balanced", "cpu": "auto", "gpu": "auto"}],
    "apps": ["", "", "", ""],
}
MODES = ("quiet", "balanced", "performance", "turbo", "eco")
WARMEST, COOLEST = 2500, 5500  # kelvin at 100 and at 0

# id: (name, folders, program that must be closed)
CACHES = {
    "thumbnails": ("Thumbnails", [CACHE + "/thumbnails"], None),
    "chrome": ("Google Chrome cache", [CACHE + "/google-chrome"], "chrome"),
    "chromium": ("Chromium cache", [CACHE + "/chromium"], "chromium"),
    "firefox": ("Firefox cache", [CACHE + "/mozilla/firefox"], "firefox"),
    "yay": ("AUR build files", [CACHE + "/yay", CACHE + "/paru"], "yay"),
    "dev": ("npm, pnpm, pip and uv downloads", [HOME + "/.npm/_cacache", CACHE + "/pnpm", CACHE + "/pip", CACHE + "/uv"], None),
}


def read(path, default=""):
    try:
        with open(ROOT + path, encoding="utf-8", errors="replace") as handle:
            return handle.read().strip()
    except OSError:
        return default


def number(path, scale=1):
    try:
        return round(float(read(path)) / scale)
    except ValueError:
        return None


def run(command, timeout=10):
    try:
        return subprocess.run(command, timeout=timeout, check=False, text=True,
                              stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    except (OSError, subprocess.TimeoutExpired):
        return subprocess.CompletedProcess(command, 127, "", "")


def write_json(path, data):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path + ".new", "w", encoding="utf-8") as handle:
        json.dump(data, handle, indent=2, ensure_ascii=False)
        handle.write("\n")
    os.replace(path + ".new", path)


def read_json(path):
    try:
        with open(path, encoding="utf-8") as handle:
            data = json.load(handle)
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


# ---------------------------------------------------------------- settings
def fan_ok(value):
    return value in ("auto", "max") or (type(value) is int and 10 <= value <= 100)


def profile_ok(p):
    return (isinstance(p, dict) and isinstance(p.get("name"), str) and 0 < len(p["name"]) <= 24
            and p.get("mode") in MODES and fan_ok(p.get("cpu")) and fan_ok(p.get("gpu")))


VALID = {
    "modeKey": lambda v: v in ("cycle", "turbo"),
    "night": lambda v: isinstance(v, bool),
    "nightLevel": lambda v: type(v) is int and 0 <= v <= 100,
    "powerSaver": lambda v: isinstance(v, bool),
    "profiles": lambda v: isinstance(v, list) and len(v) <= 12 and all(map(profile_ok, v)),
    "apps": lambda v: isinstance(v, list) and len(v) == 4 and all(isinstance(a, str) and len(a) <= 200 for a in v),
}


def settings():
    saved = read_json(SETTINGS)
    return {key: saved[key] if key in saved and VALID[key](saved[key]) else value for key, value in DEFAULTS.items()}


def save(**changes):
    for key, value in changes.items():
        if key not in VALID or not VALID[key](value):
            raise ValueError(f"bad value for {key}")
    write_json(SETTINGS, {**read_json(SETTINGS), **changes})


# ------------------------------------------------------------- night light
def temperature():
    # When the night light isn't running, hyprctl prints an error full of digits.
    found = re.fullmatch(r"(\d{4,5})(\.\d+)?\s*K?", run(["hyprctl", "hyprsunset", "temperature"], 3).stdout.strip())
    return int(found.group(1)) if found else None


def night_is_on():
    now = temperature()
    return now is not None and now < 6000  # the same line Omarchy draws


def night(on, level):
    """Like omarchy-toggle-nightlight, which only knows one strength."""
    wanted = round(COOLEST - (COOLEST - WARMEST) * level / 100) if on else 6500
    running = run(["omarchy-runs-hyprsunset"], 3).returncode == 0
    if not running:
        if not on:
            return True
        subprocess.Popen(["setsid", "uwsm-app", "--", "hyprsunset"], stdin=subprocess.DEVNULL,
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    # One that is still starting sets its own temperature last: ask until it stays.
    stayed = 0
    for _ in range(20):
        if temperature() == wanted:
            stayed += 1
            if running or stayed == 3:
                break
        else:
            stayed = 0
            run(["hyprctl", "hyprsunset", "temperature", str(wanted)], 3)
        time.sleep(0.2)
    if not on:
        run(["hyprctl", "hyprsunset", "identity"], 3)  # even 6500 K tints a little
    run(["omarchy-shell", "-q", "nightlight", "refresh"], 3)
    return temperature() == wanted


# ------------------------------------------------------------------ screen
def plugged_in():
    return not any(read(p[len(ROOT):]) == "0" for p in glob.glob(ROOT + "/sys/class/power_supply/A*/online"))


def rate_of(mode):
    return float(mode.split("@")[1].removesuffix("Hz"))


def screen():
    """Laptop screen only, and only until Hyprland reloads: Omarchy's saved
    choice for the monitor is never changed."""
    saving = settings()["powerSaver"] and not plugged_in()
    before, changed = read_json(RATES), False
    try:
        monitors = json.loads(run(["hyprctl", "monitors", "-j"], 5).stdout)
    except ValueError:
        return False
    for m in monitors:
        name, size = m["name"], f'{m["width"]}x{m["height"]}'
        if not re.fullmatch(r"eDP-\d+", name):
            continue
        if saving and m["refreshRate"] > 61:
            slow = [mode for mode in m["availableModes"] if mode.startswith(size + "@") and 59 < rate_of(mode) < 61]
            if not slow:
                continue
            before[name], target = f'{size}@{m["refreshRate"]:.2f}', slow[0].removesuffix("Hz")
        elif not saving and name in before:
            target = before.pop(name)
            if m["refreshRate"] > 61 or not target.startswith(size + "@"):
                changed = True  # already changed by someone else
                continue
        else:
            continue
        run(["hyprctl", "eval", f'hl.monitor({{ output = "{name}", mode = "{target}", position = "{m["x"]}x{m["y"]}", '
             f'scale = {m["scale"]:g}, transform = {int(m["transform"])} }})'], 5)
        changed = True
    if changed:
        write_json(RATES, before)
    return True


# ----------------------------------------------------------------- checkup
def memory_speed():
    """MT/s printed on the slowest module, from its own DDR5 data chip."""
    speeds = []
    for path in glob.glob(ROOT + "/sys/bus/i2c/drivers/spd5118/*/eeprom"):
        try:
            with open(path, "rb") as handle:
                data = handle.read(22)
        except OSError:
            continue
        picoseconds = int.from_bytes(data[20:22], "little") if len(data) == 22 and data[2] == 0x12 else 0
        if picoseconds:
            speeds.append(round(2_000_000 / picoseconds / 400) * 400)
    return {"modules": len(speeds), "speed": min(speeds) if speeds else None}


def os_name():
    version = run(["omarchy", "version"], 5).stdout.strip()
    return f"Omarchy {version}" if version else "Omarchy"


def checkup():
    battery = next(iter(sorted(glob.glob(ROOT + "/sys/class/power_supply/BAT*"))), "")[len(ROOT):]
    full, design = number(battery + "/charge_full"), number(battery + "/charge_full_design")
    disk = shutil.disk_usage(HOME)
    ssd = next(iter(sorted(glob.glob(ROOT + "/sys/class/nvme/nvme*"))), "")[len(ROOT):]
    heat = next((p[len(ROOT):-4] for p in glob.glob(ROOT + "/sys/class/hwmon/*/name") if read(p[len(ROOT):]) == "nvme"), "")
    info = {line.split(":")[0]: int(line.split()[1]) / 1048576 for line in read("/proc/meminfo").splitlines() if ":" in line}
    total = info.get("MemTotal", 0)
    used = total - info.get("MemAvailable", 0)
    cpu = next((l.split(":", 1)[1].strip() for l in read("/proc/cpuinfo").splitlines() if l.startswith("model name")), "")
    return {
        "time": time.strftime("%Y-%m-%d %H:%M"),
        "battery": {"level": number(battery + "/capacity"), "temp": number(battery + "/temp", 10),
                    "cycles": number(battery + "/cycle_count"), "status": read(battery + "/status"),
                    "health": min(100, round(100 * full / design)) if full and design else None},
        "storage": {"model": read(ssd + "/model") if ssd else "SSD", "temp": number(heat + "temp1_input", 1000) if heat else None,
                    "free": round(disk.free / 1e9), "total": round(disk.total / 1e9),
                    "usage": round(100 * (1 - disk.free / disk.total))},
        "ram": {"used": round(used, 1), "total": round(total, 1), "usage": round(100 * used / total) if total else None,
                **memory_speed()},
        # Nothing here identifies the machine: no serial numbers.
        "system": [["Model", read("/sys/class/dmi/id/product_name")], ["BIOS", read("/sys/class/dmi/id/bios_version")],
                   ["Processor", cpu], ["System", os_name()], ["Kernel", os.uname().release],
                   ["NVIDIA driver", read("/sys/module/nvidia/version") or "–"]],
    }


# ----------------------------------------------------------------- cleanup
def size_of(path):
    total = 0
    for folder, _, files in os.walk(path):  # does not follow links
        for name in files:
            try:
                total += os.lstat(os.path.join(folder, name)).st_blocks * 512
            except OSError:
                pass
    return total


def real_folder(path):
    """A real folder where it is expected to be, not a link to somewhere else."""
    return os.path.isdir(path) and os.path.realpath(path) == os.path.join(os.path.realpath(HOME), os.path.relpath(path, HOME))


def busy(program):
    return bool(program) and run(["pgrep", "-x", "-u", str(os.getuid()), program], 3).returncode == 0


def cleanup_list():
    items = []
    for key, (name, folders, program) in CACHES.items():
        size = sum(size_of(f) for f in folders if real_folder(f))
        if size >= 1_000_000:
            items.append({"id": key, "name": name, "size": size, "busy": busy(program)})
    return sorted(items, key=lambda item: -item["size"])


def cleanup(ids):
    if any(key not in CACHES for key in ids):
        raise ValueError("unknown item")
    freed, skipped = 0, []
    for key in ids:
        name, folders, program = CACHES[key]
        if busy(program):
            skipped.append(name)
            continue
        for folder in filter(real_folder, folders):
            before = size_of(folder)
            for entry in os.scandir(folder):
                if entry.is_dir(follow_symlinks=False):
                    shutil.rmtree(entry.path, ignore_errors=True)
                else:
                    try:
                        os.unlink(entry.path)
                    except OSError:
                        pass
            freed += before - size_of(folder)
    return {"freed": freed, "skipped": skipped, "items": cleanup_list()}


# ----------------------------------------------------------------- updates
def updates():
    """checkupdates answers 2 when there is nothing to update."""
    result = run(["checkupdates", "--nocolor"], 60)
    names = [line.split()[0] for line in result.stdout.splitlines() if line.strip()]
    return {"ok": result.returncode in (0, 2), "count": len(names), "names": names[:40]}


def main(args):
    command, rest = (args[0] if args else ""), args[1:]
    if command == "settings" and not rest:
        return {**settings(), "nightNow": night_is_on()}
    if command == "set" and len(rest) == 2:
        save(**{rest[0]: json.loads(rest[1])})
        if rest[0] == "powerSaver":
            screen()
        return {"ok": True}
    if command == "night" and len(rest) == 1:
        if rest[0] in ("on", "off"):
            save(night=rest[0] == "on")
        else:
            save(night=True, nightLevel=int(rest[0]))
        now = settings()
        return {"ok": night(now["night"], now["nightLevel"])}
    if command == "screen" and not rest:
        return {"ok": screen()}
    if command == "start" and not rest:
        now = settings()
        return {"ok": screen() and (not now["night"] or night(True, now["nightLevel"]))}
    if command == "checkup" and not rest:
        return checkup()
    if command == "cleanup":
        return cleanup(rest) if rest else {"items": cleanup_list()}
    if command == "updates" and not rest:
        return updates()
    sys.exit(__doc__)


if __name__ == "__main__":
    try:
        print(json.dumps(main(sys.argv[1:])), flush=True)
    except (ValueError, OSError) as problem:
        print(json.dumps({"ok": False, "error": str(problem)}), flush=True)
        sys.exit(1)
