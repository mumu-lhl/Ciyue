import unittest
from pathlib import Path

from PIL import Image

from check import MODES, compare


class DirectionCheckTest(unittest.TestCase):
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
