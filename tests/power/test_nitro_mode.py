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
        self.profile = self.root / "profile"
        self.profile.write_text(profile)
        (self.root / "profile_choices").write_text(choices)
        (self.root / "ACAD/online").write_text(online)
        self.p = nitro.Power(str(self.profile), str(self.root), self.daemon)

    def daemon(self, command, **_):
        """Like power-profiles-daemon: Performance already counts as balanced."""
        wanted = {"power-saver": "low-power"}.get(command[2], command[2])
        if not (wanted == "balanced" and self.profile.read_text() == "balanced-performance"):
            self.profile.write_text(wanted)
        return types.SimpleNamespace(returncode=0)

    def test_acer_cycle(self):
        seen = []
        for _ in range(4):
            self.assertTrue(self.p.next())
            seen.append((self.p.get(), self.profile.read_text()))
        self.assertEqual(seen, [("performance", "balanced-performance"), ("turbo", "performance"), ("quiet", "low-power"), ("balanced", "balanced")])

    def test_performance_back_to_balanced(self):
        self.power(ACER, "balanced-performance")
        self.assertTrue(self.p.set("balanced"))
        self.assertEqual(self.profile.read_text(), "balanced")

    def test_without_permission_or_driver(self):
        self.profile.chmod(0o444)
        self.assertEqual(self.p.modes(), ["quiet", "balanced", "turbo"])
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

        self.p.run = daemon
        self.assertTrue(self.p.set("quiet"))
        self.assertEqual(self.profile.read_text(), "low-power")

    def test_battery(self):
        self.power(ACER, "balanced", online="0")
        self.assertTrue(self.p.next())
        self.assertEqual(self.p.get(), "quiet")
        self.assertFalse(self.p.set("turbo"))


if __name__ == "__main__":
    unittest.main()
