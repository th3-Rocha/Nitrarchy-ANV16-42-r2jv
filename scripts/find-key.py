#!/usr/bin/env python3
"""Find what the laptop's special keys send. Read-only, runs for 20 seconds.

    sudo python3 scripts/find-key.py

Listens only to the built-in keyboard and Acer's own devices. Ordinary typing
keys (letters, digits, arrows, modifiers, F1-F12) are never printed.
"""
import glob
import os
import select
import struct
import sys
import time

SECONDS = 20
EVENT = struct.Struct("llHHi")
TYPING = set(range(1, 89)) | set(range(96, 112)) | {119, 125, 126, 127}
NAMES = ("AT Translated Set 2 keyboard", "10251825:00", "Acer WMI hotkeys", "Power Button")


def read(path):
    with open(path) as f:
        return f.read().strip()


def sources():
    for path in glob.glob("/sys/class/input/event*"):
        name = read(path + "/device/name")
        if name.startswith(NAMES):
            yield "input", name, "/dev/input/" + os.path.basename(path)
    for path in glob.glob("/sys/class/hidraw/hidraw*"):
        uevent = read(path + "/device/uevent")
        if ":00001025:" in uevent:  # Acer's vendor id
            yield "hid", uevent.split("HID_NAME=")[1].split("\n")[0], "/dev/" + os.path.basename(path)


def input_lines(data, pending):
    for offset in range(0, len(data) - EVENT.size + 1, EVENT.size):
        _, _, kind, code, value = EVENT.unpack_from(data, offset)
        if kind == 4 and code == 4:
            pending["scan"] = value & 0xFFFFFFFF
        elif kind == 1:
            pending["key"] = (code, value)
        elif kind == 0:
            key, scan = pending.pop("key", None), pending.pop("scan", None)
            if key and key[0] not in TYPING and key[1] == 1:
                yield f"key code {key[0]}, scan {scan:#x}" if scan is not None else f"key code {key[0]}"
            elif key is None and scan is not None:
                yield f"scan {scan:#x} with no key code"


def hid_lines(data, name):
    if "1825" in name and data and data[0] == 7:  # regular keyboard report
        special = [u for u in data[3:] if u > 0x65]
        if special:
            yield "keyboard usage " + " ".join(f"{u:#x}" for u in special)
    else:
        yield "raw " + data[:16].hex(" ")


def main():
    files = {}
    for kind, name, path in sources():
        try:
            files[os.open(path, os.O_RDONLY | os.O_NONBLOCK)] = (kind, name, path, {})
        except PermissionError:
            sys.exit("Run it with sudo.")
    print(f"Listening for {SECONDS} seconds. Press ONLY the NitroSense key, 3 times.", flush=True)
    end, seen = time.monotonic() + SECONDS, {}
    while (left := end - time.monotonic()) > 0:
        for fd in select.select(list(files), [], [], left)[0]:
            kind, name, path, pending = files[fd]
            data = os.read(fd, 4096)
            for line in input_lines(data, pending) if kind == "input" else hid_lines(data, name):
                text = f"{path} [{name}] {line}"
                seen[text] = seen.get(text, 0) + 1
                if seen[text] <= 3:
                    print(text, flush=True)
    print("Done." if seen else "Done. Nothing arrived.", flush=True)


if __name__ == "__main__":
    main()
