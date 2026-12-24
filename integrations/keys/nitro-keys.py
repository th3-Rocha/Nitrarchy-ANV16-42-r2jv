#!/usr/bin/env python3
"""Nitro keys: NitroSense opens the panel, the mode button cycles power modes.

They are not normal keyboard keys: Acer's device 1025:174B sends the reports
`04 81 ff` (NitroSense) and `04 85 ff` (mode) on hidraw. This only reads the
device. Modes go through Omarchy's own command, like its power menu.
"""
import glob
import os
import subprocess
import time

DEVICE = ":00001025:0000174B"
NITRO_KEY = bytes([0x04, 0x81])
MODE_KEY = bytes([0x04, 0x85])
PLUGGED_IN = ["power-saver", "balanced", "performance"]
ON_BATTERY = ["power-saver", "balanced"]
TOGGLE = ["omarchy-shell", "shell", "toggle", "rocha.nitrarchy", "{}"]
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
        return subprocess.run(command, timeout=5, check=False, text=True, stdout=subprocess.PIPE)
    except (OSError, subprocess.TimeoutExpired) as error:
        print(f"{command[0]} failed: {error}", flush=True)
        return None


def toggle_panel():
    run(TOGGLE)


def next_mode(current, plugged_in):
    modes = PLUGGED_IN if plugged_in else ON_BATTERY
    return modes[(modes.index(current) + 1) % len(modes)] if current in modes else "balanced"


def plugged_in(root="/sys/class/power_supply"):
    for path in glob.glob(root + "/A*/online"):
        with open(path) as f:
            return f.read().strip() == "1"
    return True


def cycle_mode():
    current = run(["powerprofilesctl", "get"])
    if not current or current.returncode != 0:
        return
    mode = next_mode(current.stdout.strip(), plugged_in())
    result = run(["omarchy-powerprofiles-set", "autodetect", mode])
    if result and result.returncode == 0:
        print(f"Mode button: {mode}", flush=True)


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


def main():
    problem = None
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
