import "dart:convert";

/// Run after parsing, including entries inserted later by dictionary scripts.
String entryDirectionScript(String mode) =>
    """
(() => {
  const mode = ${jsonEncode(mode)};
  const blocks = 'body,article,section,div,p,h1,h2,h3,h4,h5,h6,blockquote,li,ul,ol,dt,dd,td,th,figcaption';
  const targets = mode === 'auto' ? blocks : blocks + ',[dir],[style],bdi,bdo';
  const excluded = 'pre,code,script,style,svg,math,textarea,button,[contenteditable]';
  const generated = new WeakSet();
  // Older Android WebViews can move the closing bracket of an English
  // gloss to the left of the whole line in an RTL paragraph. Keep the
  // alignment but resolve the bracket pair in the text's own direction.
  // Only combine ordinary inline formatting. Separate paragraphs, controls
  // and bidi boundaries must retain their own direction and selection.
  const inline = 'a,b,strong,i,em,span,u,s,del,ins,small,sub,sup,abbr,mark,font';
  const boundary = excluded + ',[dir],' +
      inline.split(',').map(tag => ':not(' + tag + ')').join('');
  const adjusted = new WeakMap();
  function updateBrackets(el) {
    if (!el || el.dir !== 'rtl' || !el.matches(blocks) ||
        el.closest(excluded)) return;
    const text = el.querySelector(boundary) ? '' : el.textContent.trim();
    const english = /^[A-Za-z]/.test(text) && !/[^ -~]/.test(text);
    if (english && ((text.endsWith(']') && text.includes('[')) ||
                    (text.endsWith(')') && text.includes('(')))) {
      if (!adjusted.has(el)) adjusted.set(el, el.style.unicodeBidi);
      el.style.unicodeBidi = 'plaintext';
      el.style.textAlign = 'right';
    } else if (adjusted.has(el)) {
      el.style.unicodeBidi = adjusted.get(el);
      el.style.textAlign = 'start';
      adjusted.delete(el);
    }
  }
  function apply(el) {
    if (el.closest(excluded)) return;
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
    if (mode === 'rtl') updateBrackets(el);
  }
  function scan(root) {
    if (root.nodeType !== 1) return;
    if (root.matches(targets)) apply(root);
    root.querySelectorAll(targets).forEach(apply);
  }
  if (!document.body) return;
  scan(document.body);
  new MutationObserver(records => {
    for (const record of records) {
      record.addedNodes.forEach(scan);
      if (mode === 'rtl') {
        const target = record.target;
        const parent = target.nodeType === 1 ? target : target.parentElement;
        if (parent) updateBrackets(parent.closest(blocks));
      }
    }
  }).observe(document.body, {childList: true, subtree: true, characterData: mode === 'rtl'});
})();
""";
