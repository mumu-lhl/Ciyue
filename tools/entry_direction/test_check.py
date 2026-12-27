import unittest
from unittest.mock import patch
from pathlib import Path

from PIL import Image

from check import MODES, check_restart, compare, guard_session


class DirectionCheckTest(unittest.TestCase):
    @patch("check.shell", return_value="123")
    def test_provider_change(self, shell):
        with self.assertRaisesRegex(AssertionError, "provider changed"):
            guard_session("83", "123", lambda: False)

    @patch("check.shell", return_value="")
    def test_process_exit(self, shell):
        with self.assertRaisesRegex(AssertionError, "PID 123"):
            guard_session("83", "123", lambda: True)

    @patch("check.shell", return_value="456")
    @patch("check.open_entry", return_value="456")
    @patch("check.verify_render")
    def test_restart_reads_ltr_without_selecting_it(self, render, entry, shell):
        check_restart("83", "123", lambda: True)
        render.assert_called_once_with("83", "ltr", "restart-ltr")
        self.assertFalse(any("input tap" in c.args[0] for c in shell.call_args_list))
        render.side_effect = AssertionError("lost direction")
        with self.assertRaisesRegex(AssertionError, "lost direction"):
            check_restart("83", "123", lambda: True)

    def references(self):
        for family in ("66", "83"):
            for mode in MODES:
                with Image.open(Path(__file__).with_name(f"{family}-{mode}.png")) as image:
                    yield family, mode, image.convert("RGB")

    def test_allowed_offsets(self):
        for family, mode, image in self.references():
            for dx, dy in [(0, 0), (2, -3), (-2, 3)]:
                with self.subTest(family=family, mode=mode, dx=dx, dy=dy):
                    screen = Image.new("RGB", (400, 760), "white")
                    screen.paste(image, (dx, 182 + dy))
                    self.assertEqual(compare(screen, family + ".0", mode), [])

    def test_moved_period(self):
        for family, mode, image in self.references():
            # Relocate the HTML period to the right of the closing bracket.
            left = mode == "ltr" or (family == "66" and mode == "auto")
            x = 196 if left else 296
            dot = image.crop((x - 1, 24, x + 3, 28))
            image.paste("white", (x - 1, 24, x + 3, 28))
            image.paste(dot, (x + 9, 24))
            screen = Image.new("RGB", (400, 760), "white")
            screen.paste(image, (0, 182))
            with self.subTest(family=family, mode=mode):
                errors = compare(screen, family + ".0", mode)
                self.assertTrue(any(error.startswith("HTML:") for error in errors))


if __name__ == "__main__":
    unittest.main()
