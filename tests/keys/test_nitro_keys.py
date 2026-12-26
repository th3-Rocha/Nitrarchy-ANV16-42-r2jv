import importlib.util
import os
import tempfile
import unittest
from pathlib import Path

path = Path(__file__).parents[2] / "integrations/keys/nitro-keys.py"
spec = importlib.util.spec_from_file_location("nitro_keys", path)
keys = importlib.util.module_from_spec(spec)
spec.loader.exec_module(keys)


class Listen(unittest.TestCase):
    def presses(self, *reports):
        """Feeds one report per read, as hidraw does, and lists the actions."""
        count, queue, real = [], list(reports) + [b""], os.read
        os.read = lambda fd, size: queue.pop(0)
        try:
            keys.listen(0, {keys.NITRO_KEY: lambda: count.append("panel"), keys.MODE_KEY: lambda: count.append("mode")})
        finally:
            os.read = real
        return count

    def test_nitro_key_toggles_once_per_press(self):
        self.assertEqual(self.presses(b"\x04\x81\xff"), ["panel"])
        self.assertEqual(self.presses(b"\x04\x81\xff", b"\x04\x81\xff"), ["panel"])

    def test_other_reports_do_nothing(self):
        self.assertEqual(self.presses(b"\x04\x82\xff", b"\x0b\x81\xff"), [])

    def test_mode_button(self):
        self.assertEqual(self.presses(b"\x04\x85\xff", b"\x04\x81\xff"), ["mode", "panel"])

    def test_mode_key_setting(self):
        with tempfile.NamedTemporaryFile("w+") as f:
            for text, action in (('{"modeKey": "turbo"}', "turbo"), ('{"modeKey": "cycle"}', "next"), ("broken", "next"), ("[]", "next")):
                f.seek(0), f.truncate(), f.write(text), f.flush()
                self.assertEqual(keys.mode_action(f.name), action)
        self.assertEqual(keys.mode_action("/nowhere"), "next")


if __name__ == "__main__":
    unittest.main()
