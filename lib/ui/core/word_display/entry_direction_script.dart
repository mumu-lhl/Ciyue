import "dart:convert";

/// Run after parsing, including entries inserted later by dictionary scripts.
String entryDirectionScript(String mode) => """
(() => {
  const mode = ${jsonEncode(mode)};
  const blocks = 'body,article,section,div,p,h1,h2,h3,h4,h5,h6,blockquote,li,ul,ol,dt,dd,td,th,figcaption';
  function apply(el) {
    if (el.closest('pre,code,script,style,svg,math,textarea,button,[contenteditable]')) return;
    if (mode === 'auto' && el.hasAttribute('dir')) return;
    el.dir = mode;
    if (mode !== 'auto' || !el.style.textAlign) el.style.textAlign = 'start';
    if (mode !== 'auto') el.style.direction = mode;
  }
  function scan(root) {
    if (root.nodeType !== 1) return;
    if (root.matches(blocks)) apply(root);
    root.querySelectorAll(blocks).forEach(apply);
  }
  if (!document.body) return;
  scan(document.body);
  new MutationObserver(records => {
    for (const record of records) record.addedNodes.forEach(scan);
  }).observe(document.body, {childList: true, subtree: true});
})();
""";
