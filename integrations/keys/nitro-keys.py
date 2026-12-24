#!/usr/bin/env python3
"""Open the Nitrarchy panel with the NitroSense key.

The key is not a normal keyboard key: Acer's device 1025:174B sends the report
`04 81 ff` on hidraw. This only reads. Reports it doesn't know are logged once,
which helps to find the mode button.
"""
import glob
import os
import subprocess
import time

DEVICE = ":00001025:0000174B"
NITRO_KEY = bytes([0x04, 0x81])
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


def is_nitro_key(report):
    return report[:2] == NITRO_KEY


def toggle():
    try:
        subprocess.run(TOGGLE, timeout=5, check=False, stdout=subprocess.DEVNULL)
    except (OSError, subprocess.TimeoutExpired) as error:
        print(f"Could not open the panel: {error}", flush=True)


def listen(fd, on_key=toggle):
    last, unknown = 0.0, set()
    while report := os.read(fd, 256):
        if is_nitro_key(report):
            now = time.monotonic()
            if now - last >= DEBOUNCE:
                on_key()
            last = now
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
