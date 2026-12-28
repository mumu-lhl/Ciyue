// Run the generated form script against a fresh DOM for each scenario.
const assert = require("node:assert/strict");
const vm = require("node:vm");
const script = new vm.Script(require("node:fs").readFileSync(0, "utf8"));

function exercise(englishAvailable) {
  const languages = ["German", "Spanish"];
  const events = [];
  let open = -1;
  const visible = () => [1];
  class TextArea {
    getClientRects() { return visible(); }
    get value() { return this.text ?? ""; }
    set value(text) { this.text = text; }
    dispatchEvent(event) {
      events.push([event.type, event.bubbles, this.value, ...languages]);
    }
  }
  const input = new TextArea();
  const document = {
    querySelectorAll(selector) {
      if (selector === "main textarea.translate-text__input") return [input];
      if (selector === "main .translate-languages__current") {
        return languages.map((innerText, index) => ({
          innerText,
          getClientRects: visible,
          getAttribute: name => name === "aria-expanded" ? String(open === index) : null,
          click() { open = index; },
        }));
      }
      if (selector === "button.translate-picker__option" && open !== -1) {
        const choices = englishAvailable ? ["Persian", "English"] : ["Persian"];
        return choices.map(innerText => ({
          innerText,
          getClientRects: visible,
          click() { languages[open] = innerText; open = -1; },
        }));
      }
      return [];
    },
  };
  const window = {};
  window.top = window;
  const context = vm.createContext({
    window, document, HTMLTextAreaElement: TextArea,
    location: { origin: "https://translate.proton.me", pathname: "/" },
    MutationObserver: class { observe() {} disconnect() {} },
    Event: class { constructor(type, options) { this.type = type; this.bubbles = options.bubbles; } },
    setTimeout() {},
  });
  const poll = () => script.runInContext(context, { timeout: 1000 });
  for (let i = 0; i < 3; i++) {
    assert.equal(poll(), "wait");
    assert.equal(input.value, "");
    assert.deepEqual(events, []);
  }
  assert.deepEqual(languages, ["Persian", "Spanish"]);
  if (!englishAvailable) {
    assert.equal(poll(), "unsupported");
    assert.equal(input.value, "");
    assert.deepEqual(events, []);
    return;
  }
  assert.equal(poll(), "wait");
  assert.deepEqual(languages, ["Persian", "English"]);
  assert.equal(input.value, "");
  assert.equal(poll(), "done");
  assert.equal(poll(), "done");
  assert.deepEqual(events, [["input", true, "سلام", "Persian", "English"]]);
}

exercise(true);
exercise(false);
