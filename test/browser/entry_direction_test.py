"""Run the dictionary direction script against real DOM inheritance in Chromium."""
import json
from pathlib import Path
import unittest

from playwright.sync_api import sync_playwright

SOURCE = Path(__file__).resolve().parents[2] / "lib/ui/core/word_display/entry_direction_script.dart"


def run_legacy(page, source):
    # Simulate only the probe's inverted closing bracket. Keep actual layout
    # measurements for the dictionary entries under test.
    page.evaluate("""() => {
        const measure = Range.prototype.getBoundingClientRect;
        Range.prototype.getBoundingClientRect = function () {
            const node = this.startContainer;
            if (node.parentElement.style.visibility === 'hidden' &&
                    node.data === 'An omnibus. [Colloq.]') {
                return {width: 8, top: 0, left: this.startOffset ? 0 : 10};
            }
            return measure.call(this);
        };
    }""")
    page.evaluate(source)


class EntryDirectionTest(unittest.TestCase):
    def test_english_brackets_in_forced_rtl(self):
        source = SOURCE.read_text(encoding="utf-8").split('"""')[1]
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch()
            page = browser.new_page()
            page.set_content("<p>An omnibus. [Colloq.]</p><p>English [فارسی]</p>")
            run_legacy(page, source.replace('${jsonEncode(mode)}', '"rtl"'))
            gloss = page.locator("p").first
            self.assertEqual(gloss.inner_text(), "An omnibus. [Colloq.]")
            self.assertEqual(gloss.get_attribute("dir"), "rtl")
            self.assertEqual(gloss.evaluate("e => e.style.unicodeBidi"), "plaintext")
            self.assertEqual(page.locator("p").last.evaluate("e => e.style.unicodeBidi"), "")
            # Check physical glyph order and alignment, including the final period.
            positions = gloss.evaluate("""e => {
                const r = new Range();
                return Array.from(e.textContent, (_, i) => {
                    r.setStart(e.firstChild, i);
                    r.setEnd(e.firstChild, i + 1);
                    return r.getBoundingClientRect().left;
                });
            }""")
            self.assertEqual(positions, sorted(positions))
            self.assertGreater(positions[0], page.viewport_size["width"] / 2)
            gloss.evaluate("e => e.firstChild.data = 'معنی فارسی'")
            self.assertEqual(gloss.evaluate("e => e.style.unicodeBidi"), "")
            gloss.evaluate("e => e.textContent = 'Bus (noun)'")
            self.assertEqual(gloss.evaluate("e => e.style.unicodeBidi"), "plaintext")
            browser.close()

    def test_nested_english_gloss(self):
        source = SOURCE.read_text(encoding="utf-8").split('"""')[1]
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch()
            page = browser.new_page()
            page.set_content("""
                <div><p>An <strong>omnibus</strong>. [<a href="#note"><em>Colloq.</em></a>]</p></div>
                <p>English <code>[literal]</code></p>
                <p>English <b>[فارسی]</b></p>
                <p>English <bdi>[Latin]</bdi></p>
            """)
            run_legacy(page, source.replace('${jsonEncode(mode)}', '"rtl"'))
            gloss = page.locator("p").first
            self.assertEqual(gloss.evaluate("e => e.style.unicodeBidi"), "plaintext")
            self.assertEqual(gloss.inner_text(), "An omnibus. [Colloq.]")
            self.assertEqual(gloss.locator("a").get_attribute("href"), "#note")
            self.assertEqual(page.locator("div, p:not(:first-child)").evaluate_all(
                "nodes => nodes.map(n => n.style.unicodeBidi)"), [""] * 4)
            edges = gloss.evaluate("""e => {
                const r = new Range();
                r.selectNodeContents(e.querySelector('em'));
                const end = r.getBoundingClientRect().right;
                r.selectNodeContents(e.lastChild);
                return [end, r.getBoundingClientRect().left];
            }""")
            self.assertLessEqual(edges[0], edges[1] + 1)
            gloss.locator("em").evaluate("e => e.firstChild.data = 'فارسی'")
            self.assertEqual(gloss.evaluate("e => e.style.unicodeBidi"), "")
            gloss.locator("a").evaluate("e => e.innerHTML = '<i>Informal.</i>'")
            self.assertEqual(gloss.evaluate("e => e.style.unicodeBidi"), "plaintext")
            page.evaluate("""document.body.insertAdjacentHTML('beforeend',
                '<p>Bus (<span><b>noun</b></span>)</p>')""")
            self.assertEqual(page.locator("p").last.evaluate(
                "e => e.style.unicodeBidi"), "plaintext")
            browser.close()

    def test_auto_preserves_explicit_direction_and_alignment(self):
        source = SOURCE.read_text(encoding="utf-8").split('"""')[1]
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch()
            page = browser.new_page()
            page.set_content("""
                <section dir="rtl"><p style="text-align:center">Bus [block]</p>
                <span dir="rtl">Bus [dir]</span><bdi dir="rtl">Bus [bdi]</bdi>
                <span style="direction:rtl">Bus (css)</span>
                <code>bus[i]</code><span dir="ltr">Bus [ltr]</span></section>
            """)
            run_legacy(page, source.replace('${jsonEncode(mode)}', '"auto"'))
            self.assertEqual(page.locator("section > *").evaluate_all(
                "nodes => nodes.map(n => n.style.unicodeBidi)"), ["plaintext"] * 5 + [""])
            self.assertEqual(page.locator("p").evaluate("e => e.style.textAlign"), "center")
            self.assertEqual(page.locator("bdi").get_attribute("dir"), "rtl")
            css = page.locator("span:not([dir])")
            css.evaluate("e => e.firstChild.data = 'فارسی'")
            self.assertEqual(css.evaluate("e => e.style.unicodeBidi"), "")
            browser.close()

    def test_independent_rtl_runs(self):
        source = SOURCE.read_text(encoding="utf-8").split('"""')[1]
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch()
            page = browser.new_page()
            page.set_content("""
                <section>
                  <aside>Bus [block]</aside>
                  <div>فارسی <code>bus[i]</code></div>
                  <pre>get(bus)</pre>
                  <div><span dir="rtl">Bus [dir]</span></div>
                  <div><span style="direction:rtl">Bus (css)</span></div>
                  <div><bdi dir="rtl">Bus [bdi]</bdi></div>
                  <bdo dir="rtl">Keep [override]</bdo>
                  <code id="mixed">سلام [test]</code>
                  <button><code>skip(x)</code></button>
                </section>
            """)
            before = page.locator("section").text_content()
            run_legacy(page, source.replace('${jsonEncode(mode)}', '"rtl"'))
            runs = page.locator("aside,div code,pre,div span,div > bdi")
            self.assertEqual(runs.count(), 6)
            for node in runs.all():
                self.assertEqual(node.evaluate("e => e.style.unicodeBidi"), "plaintext")
                positions = node.evaluate("""e => Array.from(e.textContent, (_, i) => {
                    const r = new Range();
                    r.setStart(e.firstChild, i);
                    r.setEnd(e.firstChild, i + 1);
                    return r.getBoundingClientRect().left;
                })""")
                self.assertEqual(positions, sorted(positions))
            self.assertEqual(page.locator("section").text_content(), before)
            self.assertEqual(page.locator("section,bdo,#mixed,button code").evaluate_all(
                "nodes => nodes.map(n => n.style.unicodeBidi)"), [""] * 4)
            code = page.locator("div code")
            code.evaluate("e => e.firstChild.data = 'فارسی'")
            self.assertEqual(code.evaluate("e => e.style.unicodeBidi"), "")
            code.evaluate("e => e.innerHTML = '<b>get</b>(x)'")
            self.assertEqual(code.evaluate("e => e.style.unicodeBidi"), "plaintext")
            browser.close()

    def test_mixed_script_pairs_and_authored_overrides(self):
        source = SOURCE.read_text(encoding="utf-8").split('"""')[1]
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch()
            for mode in ("auto", "rtl", "ltr"):
                page = browser.new_page()
                page.set_content("""
                    <p>اتوبوس Bus [Colloq.]</p><p>معنی (bus)</p><p>Bus [اتوبوس]</p>
                    <p>مثال <bdo dir="ltr">Bus [<em>ABC</em>]</bdo></p>
                    <p>Bus <bdo dir="rtl">سلام</bdo></p>
                    <p><a href="#bus">اتوبوس (bus)</a></p>
                    <textarea>مثال (bus)</textarea>
                """)
                before = page.locator("body").text_content()
                overrides = page.locator("bdo").evaluate_all("els => els.map(e => e.outerHTML)")
                run_legacy(page, source.replace('${jsonEncode(mode)}', json.dumps(mode)))
                self.assertEqual(overrides, page.locator("bdo").evaluate_all(
                    "els => els.map(e => e.outerHTML)"))
                self.assertEqual(page.locator("body").text_content(), before)
                self.assertEqual(page.locator("textarea").inner_html(), "مثال (bus)")
                self.assertEqual(page.locator("a").get_attribute("href"), "#bus")
                for i, rtl in enumerate([False, False, True]):
                    coords = page.locator("p").nth(i).evaluate("""p => {
                        const walk = document.createTreeWalker(p, NodeFilter.SHOW_TEXT);
                        const xs = [];
                        while (walk.nextNode()) {
                            const n = walk.currentNode;
                            for (let j = 0; j < n.length; ++j) {
                                const r = new Range();
                                r.setStart(n, j);
                                r.setEnd(n, j + 1);
                                xs.push(r.getBoundingClientRect().left);
                            }
                        }
                        return xs.slice(p.textContent.search(/[[(]/));
                    }""")
                    self.assertEqual(coords, sorted(coords, reverse=rtl))
                page.locator("a").evaluate("e => e.textContent = 'معنی [bus]'")
                self.assertEqual(page.locator("a bdi").count(), 1)
                self.assertEqual(page.locator("a").text_content(), "معنی [bus]")
                page.close()
            browser.close()

    def test_correct_or_unmeasurable_layout_skips_legacy_changes(self):
        source = SOURCE.read_text(encoding="utf-8").split('"""')[1]
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch()
            for measurement in ("native", "zero", "error"):
                with self.subTest(measurement=measurement):
                    page = browser.new_page()
                    page.set_content("""
                        <p>An omnibus. [Colloq.]</p><p>معنی (bus)</p>
                        <bdo dir="ltr">Bus [ABC]</bdo>
                    """)
                    if measurement == "zero":
                        page.evaluate("void (Range.prototype.getBoundingClientRect = () => new DOMRect())")
                    if measurement == "error":
                        page.evaluate("""void (Range.prototype.getBoundingClientRect = () => {
                            throw new Error('no layout');
                        })""")
                    page.evaluate(source.replace('${jsonEncode(mode)}', '"rtl"'))
                    page.evaluate("""document.body.insertAdjacentHTML('beforeend',
                        '<p>اتوبوس [bus]</p><p>Bus (noun)</p>')""")
                    self.assertEqual(page.locator("p").evaluate_all(
                        "els => els.map(e => [e.dir, e.style.unicodeBidi])"),
                        [["rtl", ""]] * 4)
                    self.assertEqual(page.locator("bdi, div").count(), 0)
                    self.assertEqual(page.locator("bdo").get_attribute("dir"), "ltr")
                    page.close()
            browser.close()

    def test_manual_modes_preserve_authored_alignment(self):
        source = SOURCE.read_text(encoding="utf-8").split('"""')[1]
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch()
            for mode in ("ltr", "rtl"):
                with self.subTest(mode=mode):
                    page = browser.new_page()
                    page.set_content("""
                        <style>.center { text-align: center; }</style>
                        <p class="center">word</p>
                        <h1 style="text-align: center">Title</h1>
                        <p>plain</p>
                    """)
                    page.evaluate(source.replace('${jsonEncode(mode)}', json.dumps(mode)))
                    for sel in ("p.center", "h1"):
                        self.assertEqual(
                            page.locator(sel).evaluate("e => getComputedStyle(e).textAlign"),
                            "center")
                    self.assertEqual(
                        page.locator("p.center").evaluate("e => e.style.textAlign"), "")
                    self.assertEqual(
                        page.locator("h1").evaluate("e => e.style.textAlign"), "center")
                    plain = page.locator("p").last
                    self.assertEqual(
                        plain.evaluate("e => [e.dir, getComputedStyle(e).direction]"),
                        [mode, mode])
                    page.close()
            browser.close()

    def test_legacy_bracket_adjustment_preserves_centered_alignment(self):
        source = SOURCE.read_text(encoding="utf-8").split('"""')[1]
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch()
            page = browser.new_page()
            page.set_content(
                '<style>p.center { text-align: center; }</style>'
                '<p class="center">An omnibus. [Colloq.]</p>')
            run_legacy(page, source.replace('${jsonEncode(mode)}', '"rtl"'))
            gloss = page.locator("p.center")
            self.assertEqual(gloss.evaluate("e => e.style.unicodeBidi"), "plaintext")
            self.assertEqual(
                gloss.evaluate("e => getComputedStyle(e).textAlign"), "center")
            self.assertEqual(gloss.evaluate("e => e.style.textAlign"), "")
            browser.close()

    def test_ineligible_bracket_block_restores_styles(self):
        source = SOURCE.read_text(encoding="utf-8").split('"""')[1]
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch()
            for mode in ("auto", "rtl"):
                with self.subTest(mode=mode):
                    page = browser.new_page()
                    page.set_content('<section dir="rtl"><p id="p">Bus [Colloq.]</p></section>')
                    run_legacy(page, source.replace('${jsonEncode(mode)}', json.dumps(mode)))
                    block = page.locator("#p")
                    self.assertEqual(
                        block.evaluate("e => e.style.unicodeBidi"), "plaintext")
                    if mode == "auto":
                        page.evaluate(
                            "document.querySelector('section').setAttribute('dir', 'ltr')")
                    else:
                        block.evaluate("e => e.setAttribute('dir', 'ltr')")
                    block.evaluate("e => { e.firstChild.data = 'Bus [Colloq.] '; }")
                    self.assertEqual(block.evaluate("e => e.style.unicodeBidi"), "")
                    self.assertEqual(block.evaluate("e => e.style.textAlign"), "")
                    page.close()
            browser.close()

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
