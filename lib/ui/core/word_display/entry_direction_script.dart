import "dart:convert";

/// Run after parsing, including entries inserted later by dictionary scripts.
String entryDirectionScript(String mode) =>
    """
(() => {
  const mode = ${jsonEncode(mode)};
  const blocks = 'body,article,section,aside,main,header,footer,nav,figure,address,summary,details,div,p,h1,h2,h3,h4,h5,h6,blockquote,li,ul,ol,dt,dd,td,th,figcaption';
  const targets = blocks + ',[dir],[style],bdi,bdo,pre,code';
  const runs = blocks + ',pre,code,[dir],bdi';
  const protectedContent = 'script,style,svg,math,textarea,button,[contenteditable],bdo';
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
    if (!el || el.closest(protectedContent)) return;
    const code = el.matches('pre,code');
    if (mode === 'auto') {
      // Respect the nearest authored direction without changing dir or alignment.
      let node = el;
      while (node && !node.style.direction && !node.hasAttribute('dir')) {
        node = node.parentElement;
      }
      if (!node || (node.style.direction || node.dir) !== 'rtl') return;
    } else if (!code && el.dir !== 'rtl') return;
    const text = el.querySelector(boundary) ? '' : el.textContent.trim();
    const english = code
        ? /[A-Za-z]/.test(text) && Array.from(text).every(c => c <= '~')
        : /^[A-Za-z]/.test(text) && !/[^ -~]/.test(text);
    const pair = (text.includes('[') && text.includes(']')) ||
                 (text.includes('(') && text.includes(')'));
    if (english && pair) {
      if (!adjusted.has(el)) {
        adjusted.set(el, [el.style.unicodeBidi, el.style.textAlign]);
      }
      el.style.unicodeBidi = 'plaintext';
      if (mode === 'rtl' && el.matches(blocks + ',pre')) el.style.textAlign = 'right';
    } else if (adjusted.has(el)) {
      [el.style.unicodeBidi, el.style.textAlign] = adjusted.get(el);
      adjusted.delete(el);
    }
  }
  function apply(el) {
    if (mode === 'auto') {
      if (el.matches(runs) || el.style.direction) updateBrackets(el);
      if (!el.matches(blocks)) return;
    }
    // Code keeps its own dir, whitespace and contents. Resolve punctuation
    // locally instead of treating it as part of the surrounding paragraph.
    if (el.closest(excluded)) {
      if (mode === 'rtl' && el.matches('pre,code')) updateBrackets(el);
      return;
    }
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
      if (mode !== 'ltr') {
        const target = record.target;
        const parent = target.nodeType === 1 ? target : target.parentElement;
        let run = parent;
        while (run && !run.matches(runs) && !run.style.direction) {
          run = run.parentElement;
        }
        updateBrackets(run);
      }
    }
  }).observe(document.body, {childList: true, subtree: true, characterData: mode !== 'ltr'});
})();
""";
