#!/usr/bin/env python3
"""Read or change the fans, through Acer's own driver. No root.

    nitro-fan.py get | set CPU GPU | auto | guard

CPU and GPU are each "auto" (the laptop decides), "max", or a speed from 10 to
100 (percent). Needs acer_wmi with fan control (integrations/power/
nitrarchy-acer.conf) and the udev rule next to it. A reboot goes back to auto.

`guard` runs every few seconds from the keys service: a fan held at a fixed
speed goes back to auto when the laptop gets hot.
"""
import glob
import os
import sys
import time

HWMON = "/sys/class/hwmon"
FANS = ("cpu", "gpu")  # pwm1 and pwm2, like fan1 and fan2
MODES = {"0": "max", "1": "custom", "2": "auto"}  # the driver's pwm_enable
SLOWEST = 10  # about 2700 RPM here; it never stops a fan
TOO_HOT = 90
SETTLE = 3.0  # the firmware can take a moment to report a change it already made


def read(path):
    try:
        with open(path) as f:
            return f.read().strip()
    except OSError:
        return ""


class Fans:
    def __init__(self, root=HWMON):
        self.root = root
        self.chip = self.find("acer")

    def find(self, name):
        return next((p for p in sorted(glob.glob(self.root + "/hwmon*")) if read(p + "/name") == name), None)

    @property
    def writable(self):
        files = [f"{self.chip}/pwm{n}{end}" for n in (1, 2) for end in ("", "_enable")]
        return bool(self.chip) and all(os.access(path, os.W_OK) for path in files)

    def get(self):
        """{"cpu": "auto" | "max" | percent | None, "gpu": ...}"""
        result = {}
        for n, fan in enumerate(FANS, 1):
            mode = MODES.get(read(f"{self.chip}/pwm{n}_enable")) if self.chip else None
            if mode == "custom":
                raw = read(f"{self.chip}/pwm{n}")
                mode = round(int(raw) * 100 / 255) if raw.isdigit() else None
            result[fan] = mode
        return result

    def write(self, name, value):
        with open(f"{self.chip}/{name}", "w") as f:
            f.write(str(value))

    def matches(self, wanted):
        now = self.get()
        return all(now[fan] == value or value.isdigit() and isinstance(now[fan], int) and abs(now[fan] - int(value)) <= 2
                   for fan, value in zip(FANS, wanted))

    def set(self, cpu, gpu):
        """True, False when it was refused, or None when it was sent but the
        laptop still reports something else."""
        wanted = [cpu, gpu]
        if not self.writable or not all(v in ("auto", "max") or v.isdigit() and SLOWEST <= int(v) <= 100 for v in wanted):
            return False
        try:
            for n, value in enumerate(wanted, 1):
                if value.isdigit():
                    # Rounded up: the driver turns it back into a percentage by cutting.
                    self.write(f"pwm{n}_enable", 1)
                    self.write(f"pwm{n}", -(-int(value) * 255 // 100))
                else:
                    self.write(f"pwm{n}_enable", 0 if value == "max" else 2)
        except OSError as error:
            print(f"Could not change the fans: {error}", file=sys.stderr)
            self.release()
            return False
        limit = time.monotonic() + SETTLE
        while not self.matches(wanted):
            if time.monotonic() >= limit:
                return None
            time.sleep(0.05)
        return True

    def release(self):
        """Every fan to auto, one failing or not."""
        ok = True
        for n in (1, 2):
            try:
                self.write(f"pwm{n}_enable", 2)
            except OSError:
                ok = False
        return ok

    def hottest(self):
        chips = [chip for chip in (self.chip, self.find("k10temp")) if chip]
        values = [read(path) for chip in chips for path in glob.glob(chip + "/temp*_input")]
        return max((int(v) / 1000 for v in values if v.isdigit()), default=None)

    def guard(self):
        """True when it had to step in."""
        if not self.writable or not any(isinstance(v, int) and v < 100 for v in self.get().values()):
            return False
        hottest = self.hottest()
        return (hottest is None or hottest >= TOO_HOT) and self.release()


def main(args):
    fans, ok = Fans(), True
    if len(args) == 3 and args[0] == "set":
        ok = fans.set(args[1], args[2])
    elif args == ["auto"]:
        ok = fans.writable and fans.release()
    elif args == ["guard"]:
        if fans.guard():
            print("Too hot for a fixed fan speed: back to auto", flush=True)
        return 0
    elif args != ["get"]:
        sys.exit(__doc__)
    now = fans.get()
    print(f"cpu={now['cpu']} gpu={now['gpu']}", flush=True)
    return 0 if ok else 3 if ok is None else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
