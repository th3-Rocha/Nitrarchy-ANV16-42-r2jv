#!/usr/bin/env python3
"""Read or change the power mode, using Acer's names. No root.

    nitro-mode.py get | set quiet|balanced|performance|turbo | next

With Acer's driver, the kernel's "performance" is Turbo and
"balanced-performance" is Performance. Omarchy's command handles every mode it
knows; power-profiles-daemon sees Performance as "balanced", so that one is
written to the kernel, and so is the way back to Balanced.
"""
import glob
import os
import subprocess
import sys

PROFILE = "/sys/firmware/acpi/platform_profile"


def read(path):
    try:
        with open(path) as f:
            return f.read().strip()
    except OSError:
        return ""


class Power:
    def __init__(self, profile_path=PROFILE, supply="/sys/class/power_supply", run=subprocess.run):
        self.path, self.supply, self.run = profile_path, supply, run

    @property
    def acer(self):
        return "balanced-performance" in read(self.path + "_choices").split()

    @property
    def plugged_in(self):
        return not any(read(p) == "0" for p in glob.glob(self.supply + "/A*/online"))

    def get(self):
        profile = read(self.path)
        if profile in ("low-power", "quiet"):
            return "quiet"
        if self.acer:
            return {"performance": "turbo", "balanced-performance": "performance"}.get(profile, profile)
        return profile

    def modes(self):
        if not self.plugged_in:
            return ["quiet", "balanced"]
        if not self.acer:
            return ["quiet", "balanced", "performance"]
        direct = ["performance"] if os.access(self.path, os.W_OK) else []
        return ["quiet", "balanced", *direct, "turbo"]

    def set(self, mode):
        if mode not in self.modes():
            return False
        direct = self.acer and mode == "performance"
        omarchy = {"quiet": "power-saver", "balanced": "balanced", "turbo": "performance"}.get(mode, "performance")
        # Omarchy remembers "balanced" for Performance, never Turbo.
        command = ["omarchy-powerprofiles-set", "ac" if self.plugged_in else "battery", "balanced" if direct else omarchy]
        if self.run(command, timeout=10, check=False).returncode != 0:
            return False
        if direct or (mode == "balanced" and self.get() == "performance"):
            try:
                with open(self.path, "w") as f:
                    f.write("balanced-performance" if direct else "balanced")
            except OSError as error:
                print(f"Could not write the profile: {error}", file=sys.stderr)
                return False
        return self.get() == mode

    def next(self):
        modes, current = self.modes(), self.get()
        return self.set(modes[(modes.index(current) + 1) % len(modes)] if current in modes else "balanced")


def main(args):
    power, ok = Power(), True
    if args == ["next"]:
        ok = power.next()
    elif len(args) == 2 and args[0] == "set":
        ok = power.set(args[1])
    elif args != ["get"]:
        sys.exit(__doc__)
    print(power.get(), flush=True)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
