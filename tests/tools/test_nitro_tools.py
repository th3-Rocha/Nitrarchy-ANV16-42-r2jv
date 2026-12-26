import importlib.util
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

path = Path(__file__).parents[2] / "integrations/omarchy-plugin/nitro-tools.py"
spec = importlib.util.spec_from_file_location("nitro_tools", path)
tools = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tools)


class Tools(unittest.TestCase):
    """Everything happens in a temporary home; no real command runs."""

    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.home = Path(temp.name)
        self.commands, self.answers = [], {}
        keep = {name: getattr(tools, name) for name in ("HOME", "ROOT", "SETTINGS", "RATES", "CACHES", "run", "CALIBRATION", "STICKY_FLAG", "XKB")}
        self.addCleanup(lambda: [setattr(tools, name, value) for name, value in keep.items()])
        tools.HOME = tools.ROOT = str(self.home)
        tools.SETTINGS, tools.RATES = str(self.home / "settings.json"), str(self.home / "rates.json")
        tools.CALIBRATION, tools.STICKY_FLAG = str(self.home / "calibration.json"), str(self.home / "toggles/sticky.lua")
        tools.XKB = str(self.home / "xkb")
        tools.CACHES = {"a": ("A", [str(self.home / ".cache/a")], None), "b": ("B", [str(self.home / ".cache/b")], "browser")}
        tools.run = self.run_

    def run_(self, command, timeout=0):
        self.commands.append(command)
        code, out = self.answers.get(command[0], (1, ""))
        return subprocess.CompletedProcess(command, code, out, "")

    def fill(self, name, size=2_000_000):
        file = self.home / name
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_bytes(os.urandom(size))
        return file

    def test_settings_keep_good_values_and_refuse_bad_ones(self):
        self.assertEqual(tools.settings()["modeKey"], "cycle")
        tools.save(modeKey="turbo")
        tools.save(nightLevel=30)
        self.assertEqual((tools.settings()["modeKey"], tools.settings()["nightLevel"]), ("turbo", 30))
        for bad in ({"modeKey": "x"}, {"nightLevel": 101}, {"nightLevel": True}, {"other": 1}, {"apps": ["a"]},
                    {"profiles": [{"name": "x", "mode": "warp", "cpu": "auto", "gpu": "auto"}]},
                    {"profiles": [{"name": "x", "mode": "turbo", "cpu": 5, "gpu": "auto"}]}):
            with self.assertRaises(ValueError):
                tools.save(**bad)
        Path(tools.SETTINGS).write_text('{"modeKey": 7, "nightLevel": 10}')
        self.assertEqual((tools.settings()["modeKey"], tools.settings()["nightLevel"]), ("cycle", 10))

    def test_cleanup_only_empties_the_chosen_cache(self):
        gone, other, mine = self.fill(".cache/a/x/1"), self.fill(".cache/b/2"), self.fill("Documents/3")
        (self.home / ".cache/a/link").symlink_to(self.home / "Documents")
        self.assertEqual({i["id"] for i in tools.cleanup_list()}, {"a", "b"})
        self.assertGreaterEqual(tools.cleanup(["a"])["freed"], 2_000_000)
        self.assertFalse(gone.exists())
        self.assertTrue((self.home / ".cache/a").is_dir() and other.exists() and mine.exists())

    def test_cleanup_leaves_a_linked_folder_and_an_open_program(self):
        mine = self.fill("Documents/3")
        (self.home / ".cache").mkdir()
        (self.home / ".cache/a").symlink_to(self.home / "Documents")
        kept = self.fill(".cache/b/2")
        self.answers["pgrep"] = (0, "1")
        self.assertEqual(tools.cleanup(["a", "b"])["skipped"], ["B"])
        self.assertTrue(mine.exists() and kept.exists())
        with self.assertRaises(ValueError):
            tools.cleanup(["../Documents"])

    def monitors(self, rate, online):
        supply = self.home / "sys/class/power_supply/ACAD"
        supply.mkdir(parents=True, exist_ok=True)
        (supply / "online").write_text(online)
        screen = {"width": 1920, "height": 1200, "x": 3840, "y": 280, "scale": 1.5, "transform": 0,
                  "availableModes": ["1920x1200@180.00Hz", "1920x1200@60.00Hz", "1920x1080@180.00Hz"]}
        self.answers["hyprctl"] = (0, json.dumps([{**screen, "name": "eDP-2", "refreshRate": rate},
                                                  {**screen, "name": "HDMI-A-1", "refreshRate": 180.0}]))
        self.commands = []
        tools.screen()
        return [c[2] for c in self.commands if c[1] == "eval"]

    def test_screen_slows_on_battery_and_comes_back(self):
        self.assertEqual(self.monitors(180.001, "0"), [])  # off by default
        tools.save(powerSaver=True)
        slow = self.monitors(180.001, "0")
        self.assertEqual(len(slow), 1)  # the laptop screen only
        self.assertIn('output = "eDP-2", mode = "1920x1200@60.00", position = "3840x280", scale = 1.5', slow[0])
        self.assertEqual(self.monitors(60.0, "0"), [])
        self.assertIn('mode = "1920x1200@180.00"', self.monitors(60.0, "1")[0])
        self.assertEqual(self.monitors(180.0, "1"), [])

    def test_screen_left_alone_when_someone_chose_60(self):
        tools.save(powerSaver=True)
        self.assertEqual(self.monitors(60.0, "0") + self.monitors(60.0, "1"), [])

    def test_temperature_ignores_errors(self):
        for text, value in (("Couldn't connect to /run/user/1000/x (3)", None), ("4000", 4000), ("", None)):
            self.answers["hyprctl"] = (0, text)
            self.assertEqual(tools.temperature(), value)

    def test_updates(self):
        for answer, ok, count in (((0, "a 1 -> 2\nb 1 -> 2\n"), True, 2), ((2, ""), True, 0), ((1, ""), False, 0)):
            self.answers["checkupdates"] = answer
            result = tools.updates()
            self.assertEqual((result["ok"], result["count"]), (ok, count))

    def test_memory_speed(self):
        for name, step in (("6-0050", 357), ("6-0051", 416)):
            chip = self.home / f"sys/bus/i2c/drivers/spd5118/{name}"
            chip.mkdir(parents=True)
            (chip / "eeprom").write_bytes(bytes([0, 0, 0x12]) + bytes(17) + step.to_bytes(2, "little"))
        self.assertEqual(tools.memory_speed(), {"modules": 2, "speed": 4800})

    def battery(self, level, status="Charging"):
        folder = self.home / "sys/class/power_supply/BAT1"
        folder.mkdir(parents=True, exist_ok=True)
        (folder / "capacity").write_text(str(level))
        (folder / "status").write_text(status)

    def asked(self, name):
        found = [c[1:] for c in self.commands if c[0] == name]
        self.commands = []
        return found

    def test_calibration_goes_round_and_puts_the_limit_back(self):
        self.answers["omarchy-battery-limit"] = (0, "on\n")
        self.battery(80)
        self.assertTrue(tools.calibrate("start"))
        self.assertEqual(self.asked("omarchy-battery-limit"), [["status"], ["off"]])
        phase = lambda: tools.read_json(tools.CALIBRATION).get("phase")
        for level, status, expected in ((99, "Charging", "charge"), (100, "Full", "drain"), (11, "Discharging", "drain"),
                                        (10, "Discharging", "recharge"), (60, "Charging", "recharge")):
            self.battery(level, status)
            self.assertTrue(tools.calibrate("step"))
            self.assertEqual(phase(), expected)
        self.commands = []
        self.battery(100, "Full")
        self.assertTrue(tools.calibrate("step"))
        self.assertIsNone(phase())
        self.assertEqual(self.asked("omarchy-battery-limit"), [["on"]])

    def test_calibration_can_be_stopped_and_needs_the_limit(self):
        self.battery(50)
        self.answers["omarchy-battery-limit"] = (0, "unsupported\n")
        self.assertFalse(tools.calibrate("start"))
        self.answers["omarchy-battery-limit"] = (0, "off\n")
        self.assertTrue(tools.calibrate("start"))
        self.commands = []
        self.assertTrue(tools.calibrate("stop"))
        self.assertEqual(self.asked("omarchy-battery-limit"), [])  # it was off before
        self.assertFalse(Path(tools.CALIBRATION).exists())

    def test_limit_waits_for_a_calibration(self):
        self.answers["omarchy-battery-limit"] = (0, "off\n")
        self.battery(50)
        tools.calibrate("start")
        self.assertFalse(tools.main(["limit", "on"])["ok"])

    def keyboard(self, compiles=0):
        """A stand-in for Hyprland that keeps the options it is given."""
        self.options = "lv3:caps_switch"

        def answer(command, timeout=0):
            if command[:2] == ["hyprctl", "eval"]:
                self.options = command[2].split('"')[1]
            out = json.dumps({"str": self.options}) if command[1] == "getoption" else ""
            return subprocess.CompletedProcess(command, compiles if command[0] == "xkbcli" else 0, out, "")
        tools.run = answer

    def test_sticky_keys_on_and_off(self):
        self.keyboard()
        self.assertTrue(tools.sticky(True))
        self.assertEqual(self.options, "lv3:caps_switch,nitrarchy:sticky")
        self.assertTrue(tools.sticky_is_on() and tools.sticky(True))
        self.assertEqual(self.options, "lv3:caps_switch,nitrarchy:sticky")
        self.assertTrue(tools.sticky(False))
        self.assertEqual(self.options, "lv3:caps_switch")
        self.assertFalse(tools.sticky_is_on() or Path(tools.XKB).exists())

    def test_sticky_keys_never_leaves_a_broken_keyboard(self):
        self.keyboard(compiles=1)
        self.assertFalse(tools.sticky(True))
        self.assertEqual(self.options, "lv3:caps_switch")
        self.assertFalse(tools.sticky_is_on() or Path(tools.XKB).exists())
        mine = Path(tools.XKB) / "rules/evdev"
        mine.parent.mkdir(parents=True)
        mine.write_text("my own rules")
        with self.assertRaises(ValueError):
            tools.sticky(True)
        self.assertEqual(mine.read_text(), "my own rules")

    def test_extra_driver(self):
        self.assertIsNone(tools.extra("usb_charging"))
        with self.assertRaises(OSError):
            tools.main(["usb", "30"])
        folder = self.home / "sys/bus/wmi/drivers/nitrarchy-extras/61EF69EA-2"
        folder.mkdir(parents=True)
        (folder / "usb_charging").write_text("0")
        self.assertTrue(tools.main(["usb", "30"])["ok"])
        self.assertEqual(tools.extra("usb_charging"), 30)


if __name__ == "__main__":
    unittest.main()
