#!/usr/bin/env python3
"""Nitro keys: NitroSense opens the panel, the mode button cycles power modes.

They are not normal keyboard keys: Acer's device 1025:174B sends the reports
`04 81 ff` (NitroSense) and `04 85 ff` (mode) on hidraw. This only reads the
device. The panel's nitro-mode.py does the mode change.
"""
import glob
import json
import os
import select
import socket
import subprocess
import threading
import time

DEVICE = ":00001025:0000174B"
NITRO_KEY = bytes([0x04, 0x81])
MODE_KEY = bytes([0x04, 0x85])
TOGGLE = ["omarchy-shell", "shell", "toggle", "rocha.nitrarchy", "{}"]
MODE = ["/usr/bin/python3", os.path.expanduser("~/.config/omarchy/plugins/rocha.nitrarchy/nitro-mode.py")]
PROFILE = "/sys/firmware/acpi/platform_profile"
FAN = ["/usr/bin/python3", os.path.expanduser("~/.config/omarchy/plugins/rocha.nitrarchy/nitro-fan.py")]
TOOLS = ["/usr/bin/python3", os.path.expanduser("~/.config/omarchy/plugins/rocha.nitrarchy/nitro-tools.py")]
SETTINGS = (os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config")) + "/nitrarchy/settings.json"
CALIBRATION = (os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state")) + "/nitrarchy/calibration.json"
FAN_CHECK = 5  # seconds between looks at a fan held at a fixed speed
SETTLE = 1.0  # let Omarchy finish reacting to the charger first
DEBOUNCE = 0.3


def find_device(root="/sys/class/hidraw"):
    for path in sorted(glob.glob(root + "/hidraw*")):
        try:
            with open(path + "/device/uevent") as f:
                if DEVICE in f.read():
                    return "/dev/" + os.path.basename(path)
        except OSError:
            continue
    return None


def run(command):
    try:
        return subprocess.run(command, timeout=15, check=False, text=True, stdout=subprocess.PIPE)
    except (OSError, subprocess.TimeoutExpired) as error:
        print(f"{command[0]} failed: {error}", flush=True)
        return None


def toggle_panel():
    run(TOGGLE)


def mode_action(path=SETTINGS):
    """"Mode switch key behavior" in the panel: cycle the modes or only Turbo."""
    try:
        with open(path) as f:
            return "turbo" if json.load(f).get("modeKey") == "turbo" else "next"
    except (OSError, ValueError, AttributeError):
        return "next"


def cycle_mode():
    result = run([*MODE, mode_action()])
    if result:
        print(f"Mode button: {result.stdout.strip()}", flush=True)


def watch_profile(path=PROFILE):
    """The kernel announces every profile change, whoever made it."""
    while True:
        try:
            fd = os.open(path, os.O_RDONLY)
        except OSError:
            time.sleep(10)
            continue
        try:
            poller = select.poll()
            poller.register(fd, select.POLLPRI)
            while True:
                os.lseek(fd, 0, os.SEEK_SET)
                os.read(fd, 64)
                run([*MODE, "align"])
                poller.poll()
                time.sleep(SETTLE)
        except OSError:
            time.sleep(SETTLE)
        finally:
            os.close(fd)


def plugged_in(supply="/sys/class/power_supply"):
    for path in glob.glob(supply + "/A*/online"):
        try:
            with open(path) as f:
                return f.read().strip() == "1"
        except OSError:
            pass
    return None


def watch_charger():
    """The kernel announces the charger; the timeout covers what was missed asleep."""
    try:
        events = socket.socket(socket.AF_NETLINK, socket.SOCK_DGRAM, 15)  # NETLINK_KOBJECT_UEVENT
        events.bind((0, 1))
    except OSError as error:
        print(f"No charger events, checking now and then: {error}", flush=True)
        events = None
    before = plugged_in()
    while True:
        try:
            if events is None:
                time.sleep(5)
            elif select.select([events], [], [], 10)[0] and b"SUBSYSTEM=power_supply" not in events.recv(8192):
                continue
        except OSError:  # too many events at once; the check below still counts
            pass
        now = plugged_in()
        if now is not None and now != before:
            before = now
            if not now:
                run([*FAN, "auto"])  # a loud fan only drains the battery
            result = run([*MODE, "charger"])
            if result:
                print(f"Charger {'in' if now else 'out'}: {result.stdout.strip()}", flush=True)
            run([*TOOLS, "screen"])  # 60 Hz on battery, if that is on


def fan_held(root="/sys/class/hwmon"):
    """Whether a fan is at a fixed speed. Read here so nothing runs in auto."""
    for path in glob.glob(root + "/hwmon*/name"):
        try:
            with open(path) as f:
                if f.read().strip() != "acer":
                    continue
            for n in "12":
                with open(os.path.dirname(path) + f"/pwm{n}_enable") as f:
                    if f.read().strip() == "1":
                        return True
        except OSError:
            continue
    return False


def watch_fans():
    while True:
        time.sleep(FAN_CHECK)
        if fan_held():
            result = run([*FAN, "guard"])
            if result and result.stdout:
                print(result.stdout.strip(), flush=True)


ACTIONS = {NITRO_KEY: toggle_panel, MODE_KEY: cycle_mode}


def listen(fd, actions=ACTIONS):
    last, unknown = {}, set()
    while report := os.read(fd, 256):
        key = report[:2]
        if key in actions:
            now = time.monotonic()
            if now - last.get(key, -DEBOUNCE) >= DEBOUNCE:
                actions[key]()
            last[key] = time.monotonic()
        elif report[:4] not in unknown and len(unknown) < 32:
            unknown.add(report[:4])
            print("Unknown report: " + report[:16].hex(" "), flush=True)


def watch_calibration():
    """Moves a battery calibration on, if the person started one in the panel."""
    while True:
        if os.path.exists(CALIBRATION):
            run([*TOOLS, "calibrate", "step"])
        time.sleep(60)


def main():
    problem = None
    threading.Thread(target=run, args=([*TOOLS, "start"],), daemon=True).start()
    for watch in (watch_profile, watch_charger, watch_fans, watch_calibration):
        threading.Thread(target=watch, daemon=True).start()
    while True:
        path = find_device()
        try:
            if not path:
                raise OSError("Acer keys device not found")
            fd = os.open(path, os.O_RDONLY)
            try:
                print(f"Listening on {path}", flush=True)
                problem = None
                listen(fd)
            finally:
                os.close(fd)
        except OSError as error:
            if str(error) != problem:
                problem = str(error)
                print(f"Waiting: {problem}", flush=True)
        time.sleep(3)


if __name__ == "__main__":
    main()
