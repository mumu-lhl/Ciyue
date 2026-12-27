from pathlib import Path
import re
import unittest
from playwright.sync_api import sync_playwright


class EntryTranslationTest(unittest.TestCase):
    def test_bilingual_entry(self):
        source = (Path(__file__).resolve().parents[2] /
                  'lib/ui/core/word_display/entry_translation.dart').read_text()
        collect, restore = re.findall('r"""(.*?)"""', source, re.S)
        with sync_playwright() as playwright:
            import shutil
            browser = playwright.chromium.launch(executable_path=shutil.which('chromium') if Path('/usr/lib/chromium/chromium').exists() else None)
            page = browser.new_page()
            page.set_content('<b>hello</b><a href="#a">link</a><button>sound</button>'
                             '<i translate="no">name</i><span class="ipa">IPA</span>'
                             '<span class="notranslate">code</span>')
            original = page.locator('body').inner_html()
            self.assertEqual(page.evaluate(collect, False), ['hello', 'link'])
            self.assertTrue(page.evaluate("window.__ciyueApplyTranslations", ['سلام','<img src=x>']))
            self.assertEqual(page.locator('img').count(), 0)
            self.assertEqual(page.locator('a').get_attribute('href'), '#a')
            page.evaluate(restore)
            self.assertEqual(page.locator('body').inner_html(), original)
            page.evaluate("window.getSelection().selectAllChildren(document.querySelector('b'))")
            self.assertEqual(page.evaluate(collect, True), ['hello'])
            page.evaluate("document.querySelector('b').textContent='replacement'")
            self.assertFalse(page.evaluate("window.__ciyueApplyTranslations", ['stale']))
            browser.close()


if __name__ == '__main__':
    unittest.main()
