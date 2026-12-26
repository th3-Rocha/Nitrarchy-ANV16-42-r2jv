"""Types on the sticky layout with libxkbcommon, away from the real keyboard."""
import ctypes
import os
import unittest
from pathlib import Path

FOLDER = Path(__file__).parents[2] / "integrations/omarchy-plugin/xkb"
xkb = ctypes.CDLL("libxkbcommon.so.0")
for name in ("xkb_context_new", "xkb_keymap_new_from_names", "xkb_state_new"):
    getattr(xkb, name).restype = ctypes.c_void_p
SHIFT, CTRL, ALT, SUPER, CAPS, A, C = 50, 37, 64, 133, 66, 38, 54


class Names(ctypes.Structure):
    _fields_ = [(n, ctypes.c_char_p) for n in ("rules", "model", "layout", "variant", "options")]


class Sticky(unittest.TestCase):
    def setUp(self):
        self.type_on(b"lv3:caps_switch,nitrarchy:sticky")

    def type_on(self, options):
        context = ctypes.c_void_p(xkb.xkb_context_new(1))
        for folder in (str(FOLDER), "/etc/xkb", "/usr/share/X11/xkb"):
            if os.path.isdir(folder):
                xkb.xkb_context_include_path_append(context, folder.encode())
        names = Names(b"evdev", b"pc105", b"us", b"intl", options)
        self.keymap = ctypes.c_void_p(xkb.xkb_keymap_new_from_names(context, ctypes.byref(names), 0))
        self.assertTrue(self.keymap)
        self.state = ctypes.c_void_p(xkb.xkb_state_new(self.keymap))

    def tap(self, key):
        """Presses and lets go; answers the symbol and the modifiers it had."""
        buffer = ctypes.create_string_buffer(32)
        xkb.xkb_keysym_get_name(xkb.xkb_state_key_get_one_sym(self.state, key), buffer, 32)
        had = [n for n in ("Shift", "Control", "Mod1", "Mod4") if xkb.xkb_state_mod_name_is_active(self.state, n.encode(), 8) == 1]
        xkb.xkb_state_update_key(self.state, key, 1)
        xkb.xkb_state_update_key(self.state, key, 0)
        return buffer.value.decode(), had

    def test_one_tap_holds_for_one_key(self):
        for key, name in ((SHIFT, "Shift"), (CTRL, "Control"), (ALT, "Mod1"), (SUPER, "Mod4")):
            self.tap(key)
            self.assertEqual(self.tap(C)[1], [name])
            self.assertEqual(self.tap(C), ("c", []))

    def test_combination(self):
        self.tap(CTRL), self.tap(SHIFT)
        self.assertEqual(self.tap(C), ("C", ["Shift", "Control"]))
        self.assertEqual(self.tap(C), ("c", []))

    def test_two_taps_lock_until_the_third(self):
        self.tap(SHIFT), self.tap(SHIFT)
        self.assertEqual([self.tap(A)[0] for _ in range(3)], ["A", "A", "A"])
        self.tap(SHIFT)
        self.assertEqual(self.tap(A)[0], "a")

    def test_holding_still_works(self):
        xkb.xkb_state_update_key(self.state, SHIFT, 1)
        self.assertEqual([self.tap(A)[0], self.tap(C)[0]], ["A", "C"])
        xkb.xkb_state_update_key(self.state, SHIFT, 0)
        self.assertEqual(self.tap(A)[0], "a")

    def test_caps_still_gives_the_third_level(self):
        xkb.xkb_state_update_key(self.state, CAPS, 1)
        third = self.tap(C)[0]
        xkb.xkb_state_update_key(self.state, CAPS, 0)
        self.type_on(b"lv3:caps_switch")
        xkb.xkb_state_update_key(self.state, CAPS, 1)
        self.assertEqual(self.tap(C)[0], third)

    def test_without_the_option_nothing_changes(self):
        self.type_on(b"lv3:caps_switch,omarchy:shift_caps_compose")
        self.tap(SHIFT)
        self.assertEqual(self.tap(A)[0], "a")


if __name__ == "__main__":
    unittest.main()
