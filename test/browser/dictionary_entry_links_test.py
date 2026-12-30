"""Desktop Chromium regression for dictionary links (#725, #738); no Android app.

Setup: uv run --with playwright playwright install chromium
Run: uv run --with playwright python test/browser/dictionary_entry_links_test.py

The assertions are about the *word*, not about the URL shape: every dictionary
link is canonicalised into `gdlookup://localhost/<payload>`, and a test that
pinned the old `entry://<word>` target would break every time the container
changes (path -> query, extra parameters) without anything being wrong.
"""

from html import escape
import json
from pathlib import Path
import re
import unittest
from urllib.parse import quote, unquote

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "lib/ui/core/word_display/entry_link_script.dart"

# The word never travels in the authority part of the URL: a host is folded to
# lower case, ":" after the host is read as a port and "@" as userinfo, which is
# how `entry://Haus`, `entry://tag:sumeru` and `entry://@smk8-...` used to break.
PREFIX = "gdlookup://localhost/"

# The script declares the JS-bridge flag itself; the Dart side rewrites its
# value. The test needs both variants, so it rewrites the same declaration.
FLAG = "var __CIYUE_BRIDGE__ = false;"
LOCAL_ANCHOR_FLAG = "var __CIYUE_ROUTE_LOCAL_ANCHORS__ = false;"

# Records every callHandler call the script makes.
BRIDGE_STUB = """
window.__ciyueCalls = [];
window.flutter_inappwebview = {
  callHandler: function (name, payload) {
    window.__ciyueCalls.push([name, payload]);
  },
};
"""


def script(use_bridge=False, route_local_anchors=False):
    """The injected script, with the JS-bridge flag set the way the app sets it."""
    body = re.search(r'r"""\n(.*?)""";', SOURCE.read_text(), re.S).group(1)
    value = "true" if use_bridge else "false"
    local = "true" if route_local_anchors else "false"
    return body.replace(FLAG, f"var __CIYUE_BRIDGE__ = {value};", 1).replace(
        LOCAL_ANCHOR_FLAG, f"var __CIYUE_ROUTE_LOCAL_ANCHORS__ = {local};", 1
    )


class DictionaryEntryLinksTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.playwright = sync_playwright().start()
        cls.browser = cls.playwright.chromium.launch()
        cls.script = script()

    @classmethod
    def tearDownClass(cls):
        cls.browser.close()
        cls.playwright.stop()

    def setUp(self):
        self._open_page(self.script)

    def _open_page(self, source):
        self.page = self.browser.new_page()
        self.page.add_init_script(source)
        # A real document navigation runs the same document-start script as
        # initialUserScripts; set_content alone does not run init scripts.
        self.page.route("http://ciyue.internal/**", lambda r: r.fulfill(
            content_type="text/html", body="<!doctype html><html><body></body></html>"
        ))
        self.page.goto("http://ciyue.internal/")
        self.cdp = self.page.context.new_cdp_session(self.page)
        self.cdp.send("Page.enable")
        self.targets = []
        self.cdp.on("Page.frameRequestedNavigation", lambda e: self.targets.append(e["url"]))

    def test_persian_tap_is_opt_in_and_ignores_buttons(self):
        for enabled in (False, True):
            self.page.close()
            source = script(use_bridge=True)
            if enabled:
                source = source.replace("var __CIYUE_TAP__ = false;", "var __CIYUE_TAP__ = true;")
            self._open_page(BRIDGE_STUB + source)
            self.page.evaluate("document.body.innerHTML = '<button>واژه</button><span>می‌رَوَم</span>'")
            self.page.locator("button").click()
            self.page.locator("span").click()
            calls = self.page.evaluate("window.__ciyueCalls")
            self.assertEqual(len(calls), int(enabled))
            if enabled:
                self.assertEqual(calls[0][0], "openEntry")
                self.assertEqual(json.loads(calls[0][1])["word"], "می‌رَوَم")

    def test_persian_tap_without_bridge_navigates_to_whole_word(self):
        self.page.close()
        source = script(use_bridge=False).replace(
            "var __CIYUE_TAP__ = false;", "var __CIYUE_TAP__ = true;")
        self._open_page(BRIDGE_STUB + source)
        self.page.evaluate("document.body.innerHTML = '<span>می‌<b>رَ</b>وَم</span>'")
        self.page.locator("b").click()
        self.assertEqual([self.word_of(url) for url in self.targets], ["می‌رَوَم"])
        self.assertEqual(self.page.evaluate("window.__ciyueCalls"), [])

    def test_tap_joins_inline_fragments_only(self):
        self.page.close()
        source = script(use_bridge=True).replace(
            "var __CIYUE_TAP__ = false;", "var __CIYUE_TAP__ = true;")
        self._open_page(BRIDGE_STUB + source)
        for html, expected in [
            ("<div>other</div><span>run<b>ning</b></span><div>next</div>", "running"),
            ("<span><b>run</b><i>ning</i></span>", "running"),
            ("می‌<b>رَ</b>وَم", "می‌رَوَم"),
            ('<span style="visibility:hidden">bad</span><b>word</b>', "word"),
            ('<b>word</b><span style="visibility:hidden">bad</span>', "word"),
            ('<span style="visibility:hidden"><b style="visibility:visible">run</b></span>ning', "running"),
            ('<span style="visibility:hidden"><i style="visibility:visible">run</i></span><b>ning</b>', "running"),
            ('run<span style="visibility:hidden;padding-left:40px"></span><b>ning</b>', "ning"),
            ('run<span style="visibility:hidden;padding-left:40px;margin-left:-40px"></span><b>ning</b>', "running"),
            ('<b>run</b><span style="visibility:hidden;padding-left:40px"></span>ning', "run"),
            ("one<br><b>two</b><br>three", "two"),
        ]:
            self.page.evaluate("html => document.body.innerHTML = html", html)
            self.page.locator("b").click()
            calls = self.page.evaluate("window.__ciyueCalls.splice(0)")
            self.assertEqual([json.loads(call[1])["word"] for call in calls], [expected])

    def check_spacer_layout(self, markup, expected):
        self.page.close()
        source = script(use_bridge=True).replace(
            "var __CIYUE_TAP__ = false;", "var __CIYUE_TAP__ = true;")
        self._open_page(BRIDGE_STUB + source)
        self.page.evaluate("html => document.body.innerHTML = html", markup)
        first = self.page.locator("i").bounding_box()
        last = self.page.locator("b").bounding_box()
        self.assertGreater(last["y"], first["y"])
        self.page.locator("b").click()
        calls = self.page.evaluate("window.__ciyueCalls")
        self.assertEqual([json.loads(call[1])["word"] for call in calls], [expected])

    def test_displaced_suffix_after_hidden_spacer(self):
        self.check_spacer_layout(
            '<i>run</i><span style="visibility:hidden;padding-left:40px"></span>'
            '<b style="position:relative;top:40px">ning</b>', "ning")

    def test_soft_wrapped_suffix_after_hidden_spacer(self):
        for style in ("", "transform:translateY(0)", "translate:0 0",
                      "position:relative;top:1px"):
            with self.subTest(style=style):
                self.check_spacer_layout(
                    '<div style="font:16px monospace;width:3ch;word-break:break-all">'
                    '<i>run</i><span style="visibility:hidden"></span>'
                    f'<b style="font-size:10px;{style}">ning</b></div>', "running")

    def tearDown(self):
        self.page.close()

    def click(self, href, markup="link", keyboard=False):
        """Clicks the link and returns the href the page is about to follow."""
        self.page.evaluate("html => document.body.innerHTML = html",
                           f'<a href="{escape(href, quote=True)}">{markup}</a>')
        if keyboard:
            self.page.locator("a").focus()
            self.page.keyboard.press("Enter")
        else:
            self.page.locator("a").click()
        return self.page.locator("a").get_attribute("href")

    def target_of(self, url):
        """The (word, anchor) the WebView will look up, whatever the container."""
        self.assertTrue(url.startswith(PREFIX), f"unexpected target: {url}")
        rest = url[len(PREFIX):]
        # What #725 was about: unescaped Unicode in the URL is truncated before
        # shouldOverrideUrlLoading ever runs, so nothing may be left raw.
        self.assertTrue(rest.isascii(), f"target still carries raw bytes: {url}")
        for char in ":@#":
            self.assertNotIn(char, rest, f"{char!r} left unescaped in {url}")
        # The anchor rides as a query item, never as a fragment: a `#` in the
        # URL is a same-document position and would never reach the handler.
        payload, _, query = rest.partition("?")
        word = unquote(payload)
        anchor = None
        for pair in query.split("&"):
            name, sep, value = pair.partition("=")
            if sep and name == "gdanchor":
                anchor = unquote(value)
            elif sep and name == "word":
                # Dot-only headwords travel in the query because a dot-only
                # path segment is normalized away even when percent-encoded.
                word = unquote(value)
        return word, anchor

    def word_of(self, url):
        """The word alone, for the tests that only care about the headword."""
        return self.target_of(url)[0]

    def lookup_word(self, href, markup="link", keyboard=False):
        return self.word_of(self.click(href, markup, keyboard))

    def lookup_target(self, href, markup="link", keyboard=False):
        return self.target_of(self.click(href, markup, keyboard))

    # --- #725: the displayed text is not the lookup key -----------------------

    def test_new_tab_fallback_preserves_case_and_punctuation(self):
        self.page.evaluate("""() => {
            document.body.innerHTML = '<a href="entry://Haus:سلام/Ab">link</a>';
        }""")
        self.page.locator("a").click(modifiers=["Control"])
        self.assertTrue(self.targets)
        prefix = "ciyue-open-new-tab://localhost/?word="
        self.assertTrue(self.targets[-1].startswith(prefix), self.targets[-1])
        self.assertEqual(unquote(self.targets[-1][len(prefix):]), "Haus:سلام/Ab")

    def test_middle_click_preserves_dot_words_and_ignores_local_anchors(self):
        for word in (".", "..", "#section"):
            self.targets.clear()
            self.page.evaluate("w => document.body.innerHTML = '<a href=\"entry://' + w + '\">link</a>'", word)
            self.page.locator("a").click(button="middle")
            if word == "#section":
                self.assertFalse(self.targets)
            else:
                self.assertEqual(unquote(self.targets[-1]), "ciyue-open-new-tab://localhost/?word=" + word)

    def test_plain_click_dot_words_survive_url_normalization(self):
        # A dot-only path segment (`.` / `..`) is normalized away by Chromium
        # even when percent-encoded, so the headword rides in `?word=` and the
        # *navigated* URL must still carry it. Assert on the CDP navigation
        # event, not on get_attribute('href'), which is pre-normalization.
        for word in (".", ".."):
            self.targets.clear()
            self.page.evaluate(
                "w => document.body.innerHTML = '<a href=\"entry://' + w + '\">link</a>'",
                word,
            )
            self.page.locator("a").click()
            self.assertTrue(self.targets, word)
            self.assertEqual(self.target_of(self.targets[-1]), (word, None))

    def test_issue_725_targets(self):
        # Minimal links from the three supplied MDX files. The visible text is
        # not the key: one renders a full-width ～, another a CSS <tilde>.
        for word, markup in [
            ("怀刷", "怀～"),
            ("人怕出名猪怕壮", "人<tilde></tilde>出名猪怕壮"),
            ("卡尺", "卡尺"),
        ]:
            with self.subTest(word=word):
                self.assertEqual(self.lookup_word("entry://" + word, markup), word)

    def test_clicking_a_nested_element(self):
        self.page.evaluate('''() => {
          document.body.innerHTML = '<a href="entry://怀刷"><span>怀～</span></a>';
        }''')
        self.page.locator("span").click()
        href = self.page.locator("a").get_attribute("href")
        self.assertEqual(self.word_of(href), "怀刷")

    def test_keyboard_activation(self):
        self.assertEqual(self.lookup_word("entry://卡尺", keyboard=True), "卡尺")

    # --- #738: ASCII characters that the URL grammar used to eat --------------

    def test_url_metacharacters_reach_the_dictionary(self):
        for word in [
            "tag:sumeru",         # ":" was parsed as a port -> FormatException
            "@smk8-000001-0001",  # "@" was parsed as userinfo and dropped
            "a/b",                # "/" would start a new path segment
            "A?B",                # "?" would start a query
        ]:
            with self.subTest(word=word):
                self.assertEqual(self.lookup_word("entry://" + word), word)

    def test_ascii_case_is_preserved(self):
        # Host names are case-insensitive, so `entry://Haus` arrived as "haus".
        for word in ["Haus", "CamelCase", "CYCD0001", "卡拉OK"]:
            with self.subTest(word=word):
                self.assertEqual(self.lookup_word("entry://" + word), word)

    def test_bword_links_are_entry_links(self):
        # Babylon spelling of the same thing (クラウン独和).
        self.assertEqual(self.lookup_word("bword://Abend"), "Abend")

    def test_bword_links_carry_the_same_anchor(self):
        # Both schemes go through the same `#` parser in the page script.
        self.assertEqual(
            self.lookup_target("bword://tag#sumeru"), ("tag", "sumeru")
        )
        self.assertEqual(
            self.lookup_target("bword://tag##sumeru"), ("tag#sumeru", None)
        )

    # --- the payload is a reversible, injective encoding ----------------------

    def test_escaped_links_are_decoded_once(self):
        self.assertEqual(self.lookup_word("entry://%E5%8D%A1尺"), "卡尺")

    def test_a_literal_percent_survives(self):
        # %2541 -> "%41": encode(decode(w)) must be injective, or a headword
        # that really contains "%41" becomes indistinguishable from "A".
        self.assertEqual(self.lookup_word("entry://%2541"), "%41")

    def test_a_lone_hash_splits_the_headword_from_the_anchor(self):
        word, anchor = self.lookup_target("entry://怀刷#section")
        self.assertEqual(word, "怀刷")
        self.assertEqual(anchor, "section")

    def test_a_doubled_hash_escapes_a_literal_hash(self):
        # `##` is the only way to name a headword that contains a `#`.
        word, anchor = self.lookup_target("entry://tag##sumeru")
        self.assertEqual(word, "tag#sumeru")
        self.assertIsNone(anchor)

    def test_escaping_and_splitting_combine(self):
        word, anchor = self.lookup_target("entry://tag##sumeru#x")
        self.assertEqual(word, "tag#sumeru")
        self.assertEqual(anchor, "x")
        word, anchor = self.lookup_target("entry://tag###sumeru")
        self.assertEqual(word, "tag#")
        self.assertEqual(anchor, "sumeru")

    def test_percent_encoded_hash_is_a_literal_hash(self):
        # %23 is a literal `#` in the headword, not a separator.
        word, anchor = self.lookup_target("entry://A%23B")
        self.assertEqual(word, "A#B")
        self.assertIsNone(anchor)

    # --- in-place scrolling ---------------------------------------------------

    def _load_scroll_page(self, target_attr):
        """The link sits at the top, the anchor 2000px below it."""
        self.page.evaluate('''attr => {
          document.body.innerHTML =
            '<a href="entry://#sumeru">jump</a>' +
            '<div style="height:2000px"></div>' +
            '<a ' + attr + '="sumeru">target</a>';
        }''', target_attr)

    def test_anchor_only_link_scrolls_instead_of_navigating(self):
        self._load_scroll_page("id")
        self.page.locator('a[href="entry://#sumeru"]').click()
        # There is no headword to look up, so nothing may reach the handler.
        self.assertFalse(self.targets, "an anchor-only link must not navigate")
        self.assertGreater(self.page.evaluate("window.scrollY"), 0)

    def test_expansion_passes_the_local_anchor_to_the_host(self):
        self.page.close()
        self._open_page(script(route_local_anchors=True))
        self._load_scroll_page("id")
        self.page.locator('a[href="entry://#sumeru"]').click()

        href = self.page.locator("a[href]").get_attribute("href")
        self.assertEqual(self.target_of(href), ("", "sumeru"))
        self.assertTrue(self.targets, "click did not request navigation")
        self.assertEqual(self.page.evaluate("window.scrollY"), 0)

    def test_anchor_only_link_matches_a_name_attribute(self):
        self._load_scroll_page("name")
        self.page.locator('a[href="entry://#sumeru"]').click()
        self.assertFalse(self.targets, "an anchor-only link must not navigate")
        self.assertGreater(self.page.evaluate("window.scrollY"), 0)

    def test_a_missing_anchor_leaves_the_page_alone(self):
        self.page.evaluate('''() => {
          document.body.innerHTML = '<a href="entry://#absent">jump</a>';
        }''')
        self.page.locator('a[href="entry://#absent"]').click()
        self.assertEqual(self.page.evaluate("window.scrollY"), 0)

    def test_canonical_gdlookup_is_left_alone(self):
        href = PREFIX + quote("怀刷")
        self.assertEqual(self.click(href), href)

    # --- what must not change -------------------------------------------------

    def test_clicking_still_navigates(self):
        # The rewriter stays transparent: no preventDefault, the WebView still
        # receives a navigation action it can intercept.
        self.click("entry://怀刷")
        self.assertTrue(self.targets, "click did not request navigation")
        self.assertEqual(self.word_of(self.targets[-1]), "怀刷")

    def test_other_links_are_not_rewritten(self):
        for href in ["sound://voice.mp3", "https://example.com/", "#section"]:
            with self.subTest(href=href):
                self.page.evaluate('''href => {
                  document.body.innerHTML = '<a>link</a>';
                  const a = document.querySelector('a');
                  a.setAttribute('href', href);
                  a.addEventListener('click', e => e.preventDefault());
                }''', href)
                self.page.locator("a").click()
                self.assertEqual(self.page.locator("a").get_attribute("href"), href)

    # --- the Windows JS-bridge path -------------------------------------------

    def open_bridge_page(self):
        """A page with the JS bridge enabled and a recording callHandler."""
        page = self.browser.new_page()
        page.add_init_script(BRIDGE_STUB)
        page.add_init_script(script(use_bridge=True))
        page.route("http://ciyue.internal/**", lambda r: r.fulfill(
            content_type="text/html", body="<!doctype html><html><body></body></html>"
        ))
        page.goto("http://ciyue.internal/")
        return page

    def test_bridge_click_calls_open_entry_instead_of_navigating(self):
        # The WebView2 plugin never reports a custom-scheme navigation to
        # shouldOverrideUrlLoading, so on Windows the click has to reach Dart
        # through the JS bridge.
        page = self.open_bridge_page()
        try:
            page.evaluate("html => document.body.innerHTML = html",
                          '<a href="entry://怀刷">link</a>')
            page.locator("a").click()

            calls = page.evaluate("() => window.__ciyueCalls")
            self.assertEqual(len(calls), 1)
            name, payload = calls[0]
            self.assertEqual(name, "openEntry")
            self.assertEqual(json.loads(payload), {"word": "怀刷", "anchor": ""})
            # The bridge handles the click; it must not also navigate.
            self.assertEqual(page.url, "http://ciyue.internal/")
        finally:
            page.close()

    def test_bridge_click_carries_the_anchor(self):
        page = self.open_bridge_page()
        try:
            page.evaluate("html => document.body.innerHTML = html",
                          '<a href="entry://怀刷#section">link</a>')
            page.locator("a").click()

            calls = page.evaluate("() => window.__ciyueCalls")
            self.assertEqual(len(calls), 1)
            name, payload = calls[0]
            self.assertEqual(name, "openEntry")
            self.assertEqual(
                json.loads(payload), {"word": "怀刷", "anchor": "section"}
            )
        finally:
            page.close()

    def test_bridge_click_plays_a_sound_resource(self):
        page = self.open_bridge_page()
        try:
            page.evaluate("html => document.body.innerHTML = html",
                          '<a href="sound://voice.mp3">spk</a>')
            page.locator("a").click()

            calls = page.evaluate("() => window.__ciyueCalls")
            self.assertEqual(calls, [["playSoundResource", "voice.mp3"]])
            self.assertEqual(page.url, "http://ciyue.internal/")
        finally:
            page.close()

    def test_bridge_click_preserves_special_characters_in_a_sound_name(self):
        page = self.open_bridge_page()
        try:
            for href, expected in [
                ("sound://a#b.mp3", "a#b.mp3"),
                ("sound://a%23b.mp3", "a#b.mp3"),
                ("sound://a##b.mp3", "a##b.mp3"),
                ("sound://a%23%23b.mp3", "a##b.mp3"),
                ("sound://localhost/%61%23%62%2E%6D%70%33", "a#b.mp3"),
                ("sound://a@b.mp3", "a@b.mp3"),
                ("sound://a:b.mp3", "a:b.mp3"),
            ]:
                with self.subTest(href=href):
                    page.evaluate("html => document.body.innerHTML = html",
                                  f'<a href="{href}">spk</a>')
                    page.locator("a").click()
                    calls = page.evaluate("() => window.__ciyueCalls")
                    self.assertEqual(calls[-1], ["playSoundResource", expected])
        finally:
            page.close()


if __name__ == "__main__":
    unittest.main()
