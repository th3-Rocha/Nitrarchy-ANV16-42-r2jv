import importlib.util
import os
import tempfile
import unittest
from pathlib import Path

path = Path(__file__).parents[2] / "integrations/omarchy-plugin/nitro-fan.py"
spec = importlib.util.spec_from_file_location("nitro_fan", path)
nitro = importlib.util.module_from_spec(spec)
spec.loader.exec_module(nitro)


class Fan(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        for chip, files in {
            "hwmon0": {"name": "k10temp", "temp1_input": "60000"},
            "hwmon1": {"name": "acer", "temp1_input": "50000", "pwm1": "0", "pwm2": "0", "pwm1_enable": "2", "pwm2_enable": "2"},
        }.items():
            (self.root / chip).mkdir()
            for name, text in files.items():
                (self.root / chip / name).write_text(text)
        self.fans = nitro.Fans(str(self.root))

    def file(self, name):
        return (self.root / "hwmon1" / name).read_text()

    def test_modes(self):
        self.assertEqual(self.fans.get(), {"cpu": "auto", "gpu": "auto"})
        self.assertTrue(self.fans.set("max", "max"))
        self.assertEqual((self.file("pwm1_enable"), self.file("pwm2_enable")), ("0", "0"))
        self.assertTrue(self.fans.set("45", "auto"))
        self.assertEqual((self.file("pwm1_enable"), self.file("pwm2_enable")), ("1", "2"))
        self.assertEqual(self.fans.get(), {"cpu": 45, "gpu": "auto"})

    def test_driver_gets_the_asked_percentage(self):
        for value in range(10, 101):
            self.assertTrue(self.fans.set(str(value), "auto"))
            self.assertEqual(int(self.file("pwm1")) * 100 // 255, value)

    def test_refuses_unsafe_values(self):
        for bad in ("0", "9", "101", "-5", "off", ""):
            self.assertFalse(self.fans.set(bad, "auto"))
            self.assertFalse(self.fans.set("auto", bad))
        self.assertEqual(self.fans.get(), {"cpu": "auto", "gpu": "auto"})

    def test_a_failed_write_goes_back_to_auto(self):
        real = self.fans.write

        def write(name, value):
            if name == "pwm2":
                raise OSError("refused")
            real(name, value)

        self.fans.write = write
        self.assertFalse(self.fans.set("50", "50"))
        self.assertEqual(self.fans.get(), {"cpu": "auto", "gpu": "auto"})

    def test_a_slow_answer_is_not_a_failure(self):
        """Seen on the ANV16-42: Max worked, but the panel said it did not."""
        real, reads = self.fans.get, []

        def late():
            reads.append(1)
            return {"cpu": "auto", "gpu": "auto"} if len(reads) < 5 else real()

        self.fans.get = late
        self.assertTrue(self.fans.set("max", "max"))

    def test_a_change_that_never_shows_is_told_apart(self):
        self.fans.get = lambda: {"cpu": "auto", "gpu": "auto"}
        nitro.SETTLE, before = 0.1, nitro.SETTLE
        try:
            self.assertIsNone(self.fans.set("max", "max"))
        finally:
            nitro.SETTLE = before
        self.assertEqual(self.file("pwm1_enable"), "0")  # what was asked stays

    def test_guard(self):
        hot = self.root / "hwmon0/temp1_input"
        self.assertFalse(self.fans.guard())
        self.fans.set("40", "auto")
        self.assertFalse(self.fans.guard())
        hot.write_text("90000")
        self.assertTrue(self.fans.guard())
        self.assertEqual(self.fans.get(), {"cpu": "auto", "gpu": "auto"})
        self.fans.set("max", "100")
        self.assertFalse(self.fans.guard())
        self.fans.set("40", "auto")
        hot.unlink()
        (self.root / "hwmon1/temp1_input").unlink()
        self.assertTrue(self.fans.guard())

    def test_without_the_driver_option_or_rule(self):
        os.chmod(self.root / "hwmon1/pwm1_enable", 0o444)
        self.assertFalse(self.fans.set("max", "max"))
        self.assertFalse(nitro.Fans(str(self.root / "none")).set("max", "max"))
        self.assertEqual(nitro.Fans(str(self.root / "none")).get(), {"cpu": None, "gpu": None})


if __name__ == "__main__":
    unittest.main()
