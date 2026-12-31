from pathlib import Path
import re
import unittest
from playwright.sync_api import sync_playwright


class EntryTranslationTest(unittest.TestCase):
    def test_bilingual_entry(self):
        source = (Path(__file__).resolve().parents[2] /
                  'lib/ui/core/word_display/entry_translation.dart').read_text()
        collect, restore = re.findall('r"""(.*?)"""', source, re.S)[:2]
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

    def test_long_entry_and_symbols(self):
        source = (Path(__file__).resolve().parents[2] /
                  'lib/ui/core/word_display/entry_translation.dart').read_text()
        collect, restore = re.findall('r"""(.*?)"""', source, re.S)[:2]
        with sync_playwright() as playwright:
            import shutil
            browser = playwright.chromium.launch(executable_path=shutil.which('chromium') if Path('/usr/lib/chromium/chromium').exists() else None)
            page = browser.new_page()
            # Isolated symbols/digits/variation-selector and ZWJ emoji must
            # never be sent to the companion.
            page.set_content('<b>|</b><span>+=</span><i>123</i><em>word</em>'
                             '<span>/ phonetic /</span><u>\u2764\ufe0f</u>'
                             '<mark>\U0001f468\u200d\U0001f469\u200d\U0001f467</mark>')
            self.assertEqual(page.evaluate(collect, False), ['word'])
            page.evaluate(restore)

            # A single oversized text node near the 32000 char cap must not
            # abort the whole entry (the cap counts the node once, not twice).
            long_word = 'a' * 20000
            page.set_content(f'<b>{long_word}</b><i>tail</i>')
            collected = page.evaluate(collect, False)
            self.assertEqual(collected, [long_word, 'tail'])
            page.evaluate(restore)

            # An oversized first node must be clipped to the budget instead of
            # producing an empty collection (which would fail translation).
            oversized = 'a' * 33000
            page.set_content(f'<b>{oversized}</b><i>tail</i>')
            self.assertEqual(page.evaluate(collect, False), [oversized[:32000]])
            page.evaluate(restore)

            # Clipping must not split a surrogate pair at the boundary.
            boundary = 'a' * 31999 + '\U00020bb7' + 'tail'
            page.set_content(f'<b>{boundary}</b>')
            collected = page.evaluate(collect, False)
            self.assertEqual(collected, ['a' * 31999])
            self.assertTrue(page.evaluate('s => s.isWellFormed()', collected[0]))
            page.evaluate(restore)

            # More than 200 text nodes must be truncated, not rejected.
            page.set_content(''.join(f'<span>n{i}</span>' for i in range(250)))
            collected = page.evaluate(collect, False)
            self.assertEqual(len(collected), 200)
            self.assertEqual(collected[0], 'n0')
            page.evaluate(restore)

            # Empty values skip that snippet but still apply the rest.
            page.set_content('<b>first</b><i>second</i>')
            self.assertEqual(page.evaluate(collect, False), ['first', 'second'])
            self.assertTrue(page.evaluate("window.__ciyueApplyTranslations", ['', 'دوم']))
            self.assertEqual(page.locator('bdi[data-ciyue-translation="1"]').count(), 1)
            self.assertIn('دوم', page.locator('i').inner_html())
            browser.close()


if __name__ == '__main__':
    unittest.main()
