#!/usr/bin/env python3
"""Read or change the power mode, using Acer's names. No root.

    nitro-mode.py get | set eco|quiet|balanced|performance|turbo | next
                  align | menu power-saver|balanced|performance

With Acer's driver, the kernel's "low-power" is Eco, "performance" is Turbo and
"balanced-performance" is Performance. Omarchy's command handles every mode it
knows. power-profiles-daemon sees Quiet as "power-saver" and Performance as
"balanced", so those two are written to the kernel, and so is the way back.
Writing needs the udev rule in integrations/power; without it, plugged in,
Eco takes the place of Quiet and Performance is left out.

`next` is the mode button: it skips Performance. `align` keeps Omarchy's
power-saver as Quiet plugged in and Eco on battery. `menu` is what Omarchy's
battery menu calls.
"""
import glob
import os
import subprocess
import sys
import time

PROFILE = "/sys/firmware/acpi/platform_profile"
DIRECT = {"quiet": ("power-saver", "quiet"), "performance": ("balanced", "balanced-performance")}
OMARCHY = {"eco": "power-saver", "balanced": "balanced", "turbo": "performance"}
TURBO_MIN_BATTERY = 40  # NitroSense's own rule: plugged in and above this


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

    @property
    def writable(self):
        return self.acer and os.access(self.path, os.W_OK)

    @property
    def turbo_ready(self):
        levels = [read(p) for p in glob.glob(self.supply + "/BAT*/capacity")]
        return self.plugged_in and all(int(level) > TURBO_MIN_BATTERY for level in levels if level.isdigit())

    def get(self):
        profile = read(self.path)
        if profile == "low-power":
            return "eco"
        if self.acer:
            return {"performance": "turbo", "balanced-performance": "performance"}.get(profile, profile)
        return profile

    def modes(self):
        if not self.plugged_in:
            return ["eco", "balanced"]
        if not self.acer:
            return ["eco", "balanced", "performance"]
        turbo = ["turbo"] if self.turbo_ready else []
        if self.writable:
            return ["quiet", "balanced", "performance", *turbo]
        return ["eco", "balanced", *turbo]

    def set(self, mode):
        if mode not in self.modes():
            return False
        if self.acer and mode in DIRECT:
            omarchy, profile = DIRECT[mode]
            # The kernel first: asking Omarchy first would pass through Eco or
            # Balanced and flash their LED color. The daemon sees the change
            # and counts it as `omarchy`, so asking then only remembers it.
            if not self.write(profile):
                return False
            self.wait_for_daemon(omarchy)
            return self.ask_omarchy(omarchy) and (self.get() == mode or self.write(profile)) and self.get() == mode
        omarchy = OMARCHY.get(mode, "performance")
        if not self.ask_omarchy(omarchy):
            return False
        if mode == "balanced" and self.get() == "performance" and not self.write("balanced"):
            return False
        if self.get() != mode:
            # Loading the driver again leaves it out of step with
            # power-profiles-daemon, which then skips the mode it thinks is
            # already set. Another mode and back puts them in step.
            other = "power-saver" if omarchy == "balanced" else "balanced"
            if not (self.ask_omarchy(other) and self.ask_omarchy(omarchy)):
                return False
        return self.get() == mode

    def wait_for_daemon(self, profile):
        for _ in range(20):
            shown = self.run(["powerprofilesctl", "get"], timeout=5, check=False, text=True, stdout=subprocess.PIPE)
            if shown.returncode != 0 or shown.stdout.strip() == profile:
                return
            time.sleep(0.05)

    def write(self, profile):
        try:
            with open(self.path, "w") as f:
                f.write(profile)
            return True
        except OSError as error:
            print(f"Could not write the profile: {error}", file=sys.stderr)
            return False

    def align(self):
        """After the charger or Omarchy's menus changed something."""
        if not self.writable:
            return True
        wrong = {"eco": "quiet"} if self.plugged_in else {"quiet": "low-power", "performance": "balanced"}
        profile = wrong.get(self.get())
        return self.write(profile) if profile else True

    def menu(self, profile):
        if not self.acer:
            return self.ask_omarchy(profile)
        saver = "quiet" if self.plugged_in and self.writable else "eco"
        mode = {"power-saver": saver, "balanced": "balanced", "performance": "turbo"}.get(profile)
        return self.set(mode)

    def ask_omarchy(self, profile):
        command = ["omarchy-powerprofiles-set", "ac" if self.plugged_in else "battery", profile]
        return self.run(command, timeout=10, check=False).returncode == 0

    def next(self):
        modes, current = [mode for mode in self.modes() if not (self.acer and mode == "performance")], self.get()
        if current == "performance" and "turbo" in modes:
            return self.set("turbo")
        return self.set(modes[(modes.index(current) + 1) % len(modes)] if current in modes else "balanced")


def main(args):
    power, ok = Power(), True
    if args == ["next"]:
        ok = power.next()
    elif len(args) == 2 and args[0] == "set":
        ok = power.set(args[1])
    elif args == ["align"]:
        ok = power.align()
    elif len(args) == 2 and args[0] == "menu":
        ok = power.menu(args[1])
    elif args != ["get"]:
        sys.exit(__doc__)
    print(power.get(), flush=True)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
