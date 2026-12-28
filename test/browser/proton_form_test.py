"""Offline Proton form regression tests using the production Dart template."""

import json
import unittest
from pathlib import Path

from playwright.sync_api import sync_playwright

URL = "https://translate.proton.me/"
SOURCE = Path(__file__).resolve().parents[2] / "lib/services/proton_web.dart"
SCRIPT = SOURCE.read_text(encoding="utf-8").split("return '''")[1].split("'''")[0]

# Reduced markup checked against Proton Translate's index.7e668d22.js.
# Delay both opening and selection to exercise polling across DOM updates.
FORM = """
<main>
  <button class="translate-languages__current" aria-expanded="false">German</button>
  <button class="translate-languages__current" aria-expanded="false">Spanish</button>
  <textarea class="translate-text__input" maxlength="4"></textarea>
</main>
<script>
window.received = [];
// Simulate a framework tracking writes through the element's own setter.
window.directWrites = 0;
const nativeValue = Object.getOwnPropertyDescriptor(HTMLTextAreaElement.prototype, "value");
Object.defineProperty(document.querySelector("textarea"), "value", {
  get: nativeValue.get,
  set(value) {
    window.directWrites++;
    nativeValue.set.call(this, value);
  },
});
const main = document.querySelector("main");
const buttons = [...main.querySelectorAll("button")];
main.addEventListener("input", event => {
  received.push([event.target.value, ...buttons.map(b => b.innerText)]);
});
buttons.forEach((button, index) => {
  button.onclick = () => {
    button.setAttribute("aria-expanded", "true");
    setTimeout(() => {
      const option = document.createElement("button");
      option.className = "translate-picker__option";
      option.innerText = index ? "English" : "Persian";
      option.onclick = () => {
        option.remove();
        setTimeout(() => {
          button.innerText = option.innerText;
          button.setAttribute("aria-expanded", "false");
        }, 25);
      };
      main.append(option);
    }, 25);
  };
});
</script>
"""


class ProtonFormTest(unittest.TestCase):
    def test_native_input_boundary(self):
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch()
            try:
                page = browser.new_page()
                page.route("**/*", lambda route: route.fulfill(
                    content_type="text/html; charset=utf-8", body=FORM
                ))
                for text, status in [("سلام", "done"), ("سلام!", "unsupported")]:
                    with self.subTest(text=text):
                        page.goto(URL)
                        args = json.dumps(["Persian", "English", text])
                        script = SCRIPT.replace("${protonWeb.origin}", URL[:-1]).replace("$args", args)
                        result = page.wait_for_function(
                            "() => { const status = " + script.strip()
                            + "; return status === 'wait' ? false : status; }",
                            timeout=5000,
                        )
                        self.assertEqual(result.json_value(), status)
                        self.assertEqual(page.locator("main button").all_inner_texts(),
                                         ["Persian", "English"])
                        self.assertEqual(page.evaluate("window.directWrites"), 0)
                        accepted = status == "done"
                        self.assertEqual(page.locator("textarea").input_value(), text if accepted else "")
                        self.assertEqual(page.evaluate("window.received"),
                                         [[text, "Persian", "English"]] if accepted else [])
            finally:
                browser.close()


if __name__ == "__main__":
    unittest.main()
