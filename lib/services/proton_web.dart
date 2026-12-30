import "dart:convert";

import "package:ciyue/models/language.dart";
import "package:ciyue/services/proton_translate.dart";

bool isProtonPage(Uri url) =>
    url.scheme == "https" &&
    url.host == protonWeb.host &&
    url.port == 443 &&
    url.userInfo.isEmpty &&
    url.path == "/";

const _labels = {
  "auto": "Auto",
  "fa": "Persian",
  "de": "German",
  "es": "Spanish",
  "ru": "Russian",
  "vi": "Vietnamese",
  "bn": "Bangla",
  "nb": "Norwegian",
  "zh": "Chinese (Simplified)",
  "zh_HK": "Chinese (Traditional)",
  "zh_TW": "Chinese (Traditional)",
};

/// Drive only the visible text form. Wait for each picker to re-render before
/// advancing. Never submit to the site's default language on a selector miss.
String protonFormScript(String text, String from, String to) {
  String? label(String code) => _labels[code] ?? languageMap[code];
  final args = jsonEncode([label(from), label(to), text]);
  return '''
(() => {
  if (window !== window.top || location.origin !== "${protonWeb.origin}" ||
      location.pathname !== "/") return "blocked";
  const [from, to, text] = $args;
  if (!from || !to || to === "Auto") return "unsupported";
  const all = selector => [...document.querySelectorAll(selector)]
    .filter(el => el.getClientRects().length);
  const input = all("main textarea.translate-text__input")[0];
  if (!input || input.disabled || input.readOnly) return "wait";
  if (input.value && input.value !== text) return "occupied";
  // Proton may mount the introductory card after the form is ready.
  // Dismiss only its Close button, never consent or sign-in prompts.
  const dismissIntro = () => {
    const title = all("h2").find(e => e.innerText.trim() === "Welcome to Proton Translate");
    const card = all('[aria-label="Welcome to Proton Translate"]')[0] ||
      title?.closest('dialog,[role="dialog"]');
    const close = card?.querySelector('button[aria-label="Close"]');
    if (!close) return false;
    close.click();
    return true;
  };
  if (dismissIntro()) return "wait";
  const tabs = all("main .translate-languages__current");
  const more = all("main .translate-languages__more");
  const pressed = all('main .translate-languages__tab[aria-pressed="true"]');
  const labels = tabs.length === 2 ? tabs : pressed;
  const buttons = tabs.length === 2 ? tabs : more;
  if (labels.length !== 2 || buttons.length !== 2) return "wait";
  for (const [i, name] of [from, to].entries()) {
    if (labels[i].innerText.trim() === name) continue;
    const options = all('button.translate-picker__option');
    if (options.length) {
      if (buttons[i].getAttribute("aria-expanded") !== "true") return "wait";
      const match = options.find(el => el.innerText.trim() === name);
      if (!match) return "unsupported";
      match.click();
    } else if (buttons[i].getAttribute("aria-expanded") !== "true") {
      buttons[i].click();
    }
    return "wait";
  }
  if (all('[role="dialog"]').length) return "wait";
  if (input.value === text) return "done";
  if (input.maxLength > 0 && text.length > input.maxLength) return "unsupported";
  const observer = new MutationObserver(() => {
    if (dismissIntro()) observer.disconnect();
  });
  observer.observe(document.body, {childList:true, subtree:true});
  setTimeout(() => observer.disconnect(), 15000);
  Object.getOwnPropertyDescriptor(HTMLTextAreaElement.prototype, "value").set.call(input, text);
  input.dispatchEvent(new Event("input", {bubbles: true}));
  return "done";
})()
''';
}
