"""Run the dictionary direction script against real DOM inheritance in Chromium."""
import json
from pathlib import Path
import unittest

from playwright.sync_api import sync_playwright

SOURCE = Path(__file__).resolve().parents[2] / "lib/ui/core/word_display/entry_direction_script.dart"


class EntryDirectionTest(unittest.TestCase):
    def test_initial_and_inserted_content(self):
        source = SOURCE.read_text(encoding="utf-8").split('"""')[1]
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch()
            for mode in ("auto", "ltr", "rtl"):
                with self.subTest(mode=mode):
                    page = browser.new_page()
                    page.set_content("""
                        <style>p {text-align: center}</style>
                        <section dir="rtl"><p>English</p></section>
                        <p>English<span dir="rtl">שלום</span></p>
                        <pre dir="rtl">word</pre>
                    """)
                    page.evaluate(source.replace('${jsonEncode(mode)}', json.dumps(mode)))
                    page.evaluate("""document.querySelector('section').insertAdjacentHTML(
                        'beforeend', '<p>word<span dir="ltr">word</span></p>')""")
                    self.assertEqual(page.locator("pre").get_attribute("dir"), "rtl")
                    directions = page.locator("p,span").evaluate_all(
                        "nodes => nodes.map(node => node.dir)")
                    if mode == "auto":
                        self.assertEqual(directions, ["", "", "ltr", "auto", "rtl"])
                        self.assertEqual(page.locator("p").first.evaluate(
                            "e => getComputedStyle(e).textAlign"), "center")
                    else:
                        self.assertEqual(directions, [mode] * 5)
                    page.close()
            browser.close()


if __name__ == "__main__":
    unittest.main()
