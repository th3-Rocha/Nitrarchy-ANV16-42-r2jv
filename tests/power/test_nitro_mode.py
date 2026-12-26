import importlib.util
import tempfile
import types
import unittest
from pathlib import Path

path = Path(__file__).parents[2] / "integrations/omarchy-plugin/nitro-mode.py"
spec = importlib.util.spec_from_file_location("nitro_mode", path)
nitro = importlib.util.module_from_spec(spec)
spec.loader.exec_module(nitro)

ACER = "low-power quiet balanced balanced-performance performance"


class Modes(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        (self.root / "ACAD").mkdir()
        self.power(ACER, "balanced")

    def power(self, choices, profile, online="1"):
        self.asked = []
        self.profile = self.root / "profile"
        self.profile.write_text(profile)
        (self.root / "profile_choices").write_text(choices)
        (self.root / "ACAD/online").write_text(online)
        self.p = nitro.Power(str(self.profile), str(self.root), self.daemon, str(self.root / "state"))

    def daemon(self, command, **_):
        """Like power-profiles-daemon: Performance already counts as balanced."""
        now = self.profile.read_text()
        counted = {"low-power": "power-saver", "quiet": "power-saver", "balanced-performance": "balanced"}.get(now, now)
        if command[0] == "powerprofilesctl":
            return types.SimpleNamespace(returncode=0, stdout=counted + "\n")
        memory = self.root / "state/omarchy/powerprofiles" / command[1]
        memory.parent.mkdir(parents=True, exist_ok=True)
        memory.write_text(command[2])
        if command[2] != counted:
            wanted = {"power-saver": "low-power"}.get(command[2], command[2])
            self.profile.write_text(wanted)
            self.asked.append(wanted)
        return types.SimpleNamespace(returncode=0)

    def test_acer_cycle(self):
        seen = []
        self.assertEqual(self.p.modes(), ["quiet", "balanced", "performance", "turbo"])
        for _ in range(3):
            self.assertTrue(self.p.next())
            seen.append((self.p.get(), self.profile.read_text()))
        self.assertEqual(seen, [("turbo", "performance"), ("quiet", "quiet"), ("balanced", "balanced")])
        self.assertTrue(self.p.set("performance"))
        self.assertEqual(self.profile.read_text(), "balanced-performance")
        self.assertTrue(self.p.next())
        self.assertEqual(self.p.get(), "turbo")

    def test_no_mode_in_between(self):
        for start in ("balanced", "performance", "low-power"):
            for mode in ("quiet", "performance"):
                self.power(ACER, start)
                self.assertTrue(self.p.set(mode))
                self.assertEqual(self.asked, [])

    def test_turbo_needs_battery(self):
        (self.root / "BAT1").mkdir()
        (self.root / "BAT1/capacity").write_text("40")
        self.assertFalse(self.p.set("turbo"))
        (self.root / "BAT1/capacity").write_text("41")
        self.assertTrue(self.p.set("turbo"))

    def test_align_follows_the_charger(self):
        for online, before, after in [("1", "low-power", "quiet"), ("0", "quiet", "low-power"),
                                      ("0", "balanced-performance", "low-power"), ("0", "performance", "low-power"), ("1", "balanced-performance", "balanced-performance"),
                                      ("1", "performance", "performance")]:
            self.power(ACER, before, online)
            self.assertTrue(self.p.align())
            self.assertEqual(self.profile.read_text(), after)

    def omarchy_restores(self):
        """What Omarchy does by itself when the charger changes."""
        source = "ac" if (self.root / "ACAD/online").read_text() == "1" else "battery"
        self.daemon(["", source, (self.root / "state/omarchy/powerprofiles" / source).read_text().strip()])

    def test_charger(self):
        for mode in ("quiet", "balanced", "performance", "turbo"):
            for remembered in ("power-saver", "balanced"):
                for omarchy_first in (True, False):
                    with self.subTest(mode=mode, remembered=remembered, omarchy_first=omarchy_first):
                        self.power(ACER, "balanced")
                        self.daemon(["", "battery", remembered])
                        self.assertTrue(self.p.set(mode))
                        for online, expected in (("0", "eco"), ("1", mode)):
                            (self.root / "ACAD/online").write_text(online)
                            if omarchy_first:
                                self.omarchy_restores()
                            self.assertTrue(self.p.charger(settle=0))
                            self.omarchy_restores()
                            self.assertTrue(self.p.align())
                            self.assertEqual(self.p.get(), expected)

    def test_balanced_by_hand_on_battery_stays(self):
        self.assertTrue(self.p.set("quiet"))
        (self.root / "ACAD/online").write_text("0")
        real = nitro.time.sleep
        self.addCleanup(setattr, nitro.time, "sleep", real)
        nitro.time.sleep = lambda _: self.p.set("balanced")
        self.assertTrue(self.p.charger())
        self.assertTrue(self.p.align())
        self.assertEqual(self.p.get(), "balanced")

    def test_no_turbo_back_with_low_battery(self):
        self.assertTrue(self.p.set("turbo"))
        (self.root / "BAT1").mkdir()
        (self.root / "BAT1/capacity").write_text("30")
        self.assertTrue(self.p.charger(settle=0))
        self.assertEqual(self.p.get(), "balanced")
        self.assertEqual(self.p.ac_mode(), "turbo")

    def test_omarchy_menu(self):
        self.power(ACER, "balanced-performance")
        for profile, mode in [("balanced", "balanced"), ("power-saver", "quiet"), ("performance", "turbo")]:
            self.assertTrue(self.p.menu(profile))
            self.assertEqual(self.p.get(), mode)
        self.power(ACER, "balanced", online="0")
        self.assertTrue(self.p.menu("power-saver"))
        self.assertEqual(self.p.get(), "eco")
        self.assertFalse(self.p.menu("performance"))

    def test_performance_back_to_balanced(self):
        self.power(ACER, "balanced-performance")
        self.assertTrue(self.p.set("balanced"))
        self.assertEqual(self.profile.read_text(), "balanced")

    def test_without_permission_or_driver(self):
        self.profile.chmod(0o444)
        self.assertEqual(self.p.modes(), ["eco", "balanced", "turbo"])
        self.assertFalse(self.p.set("performance"))
        self.profile.chmod(0o644)
        self.power("low-power balanced performance", "performance")
        self.assertEqual(self.p.get(), "performance")
        self.assertFalse(self.p.set("turbo"))

    def test_out_of_step_after_driver_reload(self):
        self.power(ACER, "custom")
        believed = ["power-saver"]

        def daemon(command, **_):
            if command[2] != believed[0]:
                believed[0] = command[2]
                self.profile.write_text({"power-saver": "low-power"}.get(command[2], command[2]))
            return types.SimpleNamespace(returncode=0)

        self.profile.chmod(0o444)
        self.p.run = lambda command, **_: (self.profile.chmod(0o644), daemon(command), self.profile.chmod(0o444))[1]
        self.assertTrue(self.p.set("eco"))
        self.assertEqual(self.profile.read_text(), "low-power")

    def test_battery(self):
        self.power(ACER, "balanced", online="0")
        self.assertTrue(self.p.next())
        self.assertEqual(self.p.get(), "eco")
        self.assertFalse(self.p.set("turbo"))

    def test_turbo_on_off(self):
        for before in ("quiet", "balanced-performance"):
            self.power(ACER, before)
            name = self.p.get()
            self.assertTrue(self.p.turbo())
            self.assertEqual(self.p.get(), "turbo")
            self.assertTrue(self.p.turbo())
            self.assertEqual(self.p.get(), name)

    def test_turbo_on_off_does_nothing_on_battery(self):
        self.power(ACER, "low-power", online="0")
        self.assertFalse(self.p.turbo())
        self.assertEqual(self.p.get(), "eco")


if __name__ == "__main__":
    unittest.main()
