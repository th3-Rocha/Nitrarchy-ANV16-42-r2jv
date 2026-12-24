import importlib.util
import os
import unittest
from pathlib import Path

path = Path(__file__).parents[2] / "integrations/keys/nitro-keys.py"
spec = importlib.util.spec_from_file_location("nitro_keys", path)
keys = importlib.util.module_from_spec(spec)
spec.loader.exec_module(keys)


class Listen(unittest.TestCase):
    def presses(self, *reports):
        """Feeds one report per read, as hidraw does, and counts toggles."""
        count, queue, real = [], list(reports) + [b""], os.read
        os.read = lambda fd, size: queue.pop(0)
        try:
            keys.listen(0, lambda: count.append(1))
        finally:
            os.read = real
        return len(count)

    def test_nitro_key_toggles_once_per_press(self):
        self.assertEqual(self.presses(b"\x04\x81\xff"), 1)
        self.assertEqual(self.presses(b"\x04\x81\xff", b"\x04\x81\xff"), 1)

    def test_other_reports_do_nothing(self):
        self.assertEqual(self.presses(b"\x04\x82\xff", b"\x0b\x81\xff"), 0)


if __name__ == "__main__":
    unittest.main()
