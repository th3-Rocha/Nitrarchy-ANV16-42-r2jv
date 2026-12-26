#!/usr/bin/env python3
"""Read-only status stream for the Nitrarchy panel: one JSON object per line.

Stand-in for nitrod until the daemon exists; it keeps the same contract as
`nitroctl status --json`. It never writes to the hardware, and it never wakes
the NVIDIA GPU: nvidia-smi only runs while the GPU is already awake.
"""
import glob
import json
import os
import subprocess
import sys
import time

ROOT = os.environ.get("NITRO_SYSROOT", "")
INTERVAL = float(os.environ.get("NITRO_INTERVAL", "2"))
# Asking an idle GPU for data keeps it from going back to sleep, so without a
# monitor on it we ask rarely.
IDLE_GPU_INTERVAL = 30


def read(path, default=None):
    try:
        with open(ROOT + path, encoding="utf-8", errors="replace") as handle:
            return handle.read().strip()
    except OSError:
        return default


def number(path, scale=1.0):
    try:
        return float(read(path, "")) / scale
    except ValueError:
        return None


def find(pattern):
    return sorted(p[len(ROOT):] for p in glob.glob(ROOT + pattern))


def hwmon(name):
    for path in find("/sys/class/hwmon/hwmon*"):
        if read(path + "/name") == name:
            return path
    return None


def rounded(value, digits=0):
    return None if value is None else round(value, digits)


class Reader:
    def __init__(self):
        self.cpu_last = None
        self.net_last = None
        self.gpu_cache = {}
        self.gpu_asked = 0.0
        self.cpu_name = next(
            (line.split(":", 1)[1].strip() for line in (read("/proc/cpuinfo", "")).splitlines()
             if line.startswith("model name")), "CPU")
        self.gpu_dev = next(
            (d for d in find("/sys/bus/pci/devices/*")
             if read(d + "/vendor") == "0x10de" and (read(d + "/class") or "").startswith("0x03")), None)

    def cpu(self):
        fields = [int(x) for x in (read("/proc/stat", "cpu 0 0 0 0 0")).splitlines()[0].split()[1:]]
        idle, total = fields[3] + (fields[4] if len(fields) > 4 else 0), sum(fields[:8])
        usage = None
        if self.cpu_last and total > self.cpu_last[1]:
            usage = 100 * (1 - (idle - self.cpu_last[0]) / (total - self.cpu_last[1]))
        self.cpu_last = (idle, total)
        clocks = [number(p, 1000) for p in find("/sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_cur_freq")]
        clocks = [c for c in clocks if c]
        chip = hwmon("k10temp")
        return {"name": self.cpu_name, "temp": rounded(chip and number(chip + "/temp1_input", 1000)),
                "usage": rounded(usage), "mhz": rounded(max(clocks) if clocks else None)}

    def gpu(self):
        if not self.gpu_dev:
            return {"state": "missing"}
        if read(self.gpu_dev + "/power/runtime_status") != "active":
            self.gpu_cache = {}
            return {"state": "asleep"}
        on_screen = any(read(p) == "connected" for p in find(self.gpu_dev + "/drm/card*/card*-*/status"))
        now = time.monotonic()
        if self.gpu_cache and not on_screen and now - self.gpu_asked < IDLE_GPU_INTERVAL:
            return self.gpu_cache
        self.gpu_asked = now
        try:
            out = subprocess.run(
                ["nvidia-smi", "--query-gpu=name,temperature.gpu,utilization.gpu,clocks.gr,power.draw",
                 "--format=csv,noheader,nounits"],
                capture_output=True, text=True, timeout=4, check=True).stdout
            name, *values = [x.strip() for x in out.splitlines()[0].split(",")]
        except (OSError, subprocess.SubprocessError, IndexError, ValueError):
            return {"state": "awake"}

        def value(text):
            try:
                return round(float(text))
            except ValueError:
                return None
        temp, usage, mhz, watts = (list(map(value, values)) + [None] * 4)[:4]
        self.gpu_cache = {"state": "awake", "name": name, "temp": temp, "usage": usage, "mhz": mhz, "watts": watts}
        return self.gpu_cache

    @staticmethod
    def fans():
        """acer_wmi reports fan1 = CPU and fan2 = GPU, only with predator_v4 on.
        `set` is what each fan was told: "auto", "max" or a percentage."""
        chip = hwmon("acer")
        if not chip:
            return {"cpu": None, "gpu": None, "control": False, "set": {}}
        told = {}
        for fan, pwm in (("cpu", "/pwm1"), ("gpu", "/pwm2")):
            mode = {"0": "max", "1": "custom", "2": "auto"}.get(read(chip + pwm + "_enable"))
            told[fan] = rounded(number(chip + pwm, 2.55)) if mode == "custom" else mode
        return {"cpu": rounded(number(chip + "/fan1_input")), "gpu": rounded(number(chip + "/fan2_input")),
                "control": os.access(ROOT + chip + "/pwm1_enable", os.W_OK), "set": told}

    @staticmethod
    def ram():
        info = {}
        for line in read("/proc/meminfo", "").splitlines():
            key, _, rest = line.partition(":")
            info[key] = int(rest.split()[0]) / 1048576
        total = info.get("MemTotal", 0)
        used = total - info.get("MemAvailable", 0)
        return {"used": round(used, 1), "total": round(total, 1), "usage": round(100 * used / total, 1) if total else None}

    @staticmethod
    def battery():
        base = next((p for p in find("/sys/class/power_supply/BAT*")), None)
        if not base:
            return None
        full, design = number(base + "/charge_full"), number(base + "/charge_full_design")
        # The in-kernel driver uses the standard charge_types file on the battery.
        types = read(base + "/charge_types")
        return {"level": rounded(number(base + "/capacity")), "status": read(base + "/status"),
                "cycles": rounded(number(base + "/cycle_count")),
                "health": min(100, round(100 * full / design)) if full and design else None,
                "limit80": None if types is None else "[Long" in types}

    def net(self):
        now, result = time.monotonic(), {}
        counters = {}
        for path in find("/sys/class/net/*"):
            if not os.path.exists(ROOT + path + "/device"):
                continue
            kind = "wifi" if os.path.isdir(ROOT + path + "/wireless") else "ethernet"
            down, up = counters.get(kind, (0, 0))
            counters[kind] = (down + (number(path + "/statistics/rx_bytes") or 0),
                              up + (number(path + "/statistics/tx_bytes") or 0))
        for kind, (down, up) in counters.items():
            old = self.net_last and self.net_last[1].get(kind)
            if old:
                span = max(now - self.net_last[0], 0.1)
                result[kind] = {"down": max(0, round((down - old[0]) * 8 / span / 1000, 1)),
                                "up": max(0, round((up - old[1]) * 8 / span / 1000, 1))}
        self.net_last = (now, counters)
        return result

    def status(self):
        zone = hwmon("acpitz")
        mains = [read(p + "/online") for p in find("/sys/class/power_supply/*") if read(p + "/type") == "Mains"]
        return {
            "profile": read("/sys/firmware/acpi/platform_profile"),
            "profiles": (read("/sys/firmware/acpi/platform_profile_choices") or "").split(),
            "profileWritable": os.access("/sys/firmware/acpi/platform_profile", os.W_OK),
            "ac": "1" in mains, "cpu": self.cpu(), "gpu": self.gpu(), "fans": self.fans(),
            "system": {"temp": rounded(zone and number(zone + "/temp1_input", 1000))},
            "ram": self.ram(), "battery": self.battery(), "net": self.net(),
        }


def main():
    reader = Reader()
    reader.cpu(), reader.net()
    time.sleep(0.25)
    while True:
        print(json.dumps(reader.status()), flush=True)
        if "--once" in sys.argv:
            return
        time.sleep(INTERVAL)


if __name__ == "__main__":
    try:
        main()
    except (BrokenPipeError, KeyboardInterrupt):
        pass
