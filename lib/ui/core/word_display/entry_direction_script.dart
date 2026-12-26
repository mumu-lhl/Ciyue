import "dart:convert";

/// Run after parsing, including entries inserted later by dictionary scripts.
String entryDirectionScript(String mode) =>
    """
(() => {
  const mode = ${jsonEncode(mode)};
  const blocks = 'body,article,section,div,p,h1,h2,h3,h4,h5,h6,blockquote,li,ul,ol,dt,dd,td,th,figcaption';
  const targets = mode === 'auto' ? blocks : blocks + ',[dir],[style],bdi,bdo';
  const generated = new WeakSet();
  function apply(el) {
    if (el.closest('pre,code,script,style,svg,math,textarea,button,[contenteditable]')) return;
    if (mode === 'auto') {
      for (let node = el; node; node = node.parentElement) {
        if (node.style.direction || (node.hasAttribute('dir') && !generated.has(node))) return;
      }
      generated.add(el);
    } else {
      if (!el.matches(blocks + ',[dir],bdi,bdo') && !el.style.direction) return;
      el.style.direction = mode;
      el.style.textAlign = 'start';
    }
    el.dir = mode;
  }
  function scan(root) {
    if (root.nodeType !== 1) return;
    if (root.matches(targets)) apply(root);
    root.querySelectorAll(targets).forEach(apply);
  }
  if (!document.body) return;
  scan(document.body);
  new MutationObserver(records => {
    for (const record of records) record.addedNodes.forEach(scan);
  }).observe(document.body, {childList: true, subtree: true});
})();
""";
