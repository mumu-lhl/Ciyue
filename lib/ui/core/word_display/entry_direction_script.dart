import "dart:convert";

/// Run after parsing, including entries inserted later by dictionary scripts.
String entryDirectionScript(String mode) =>
    """
(() => {
  const mode = ${jsonEncode(mode)};
  if (!document.body) return;
  // Legacy WebViews can put a closing bracket before the first Latin
  // glyph in an RTL paragraph. Require that specific visual inversion.
  function needsBracketFix() {
    const probe = document.createElement('div');
    try {
      probe.style.cssText = 'all:initial;position:fixed;top:0;left:0;' +
          'visibility:hidden;pointer-events:none;white-space:nowrap;' +
          'direction:rtl;unicode-bidi:isolate;font:16px monospace';
      probe.textContent = 'An omnibus. [Colloq.]';
      document.body.appendChild(probe);
      const text = probe.firstChild;
      const range = document.createRange();
      function rect(index) {
        range.setStart(text, index);
        range.setEnd(text, index + 1);
        return range.getBoundingClientRect();
      }
      const first = rect(0);
      const last = rect(text.length - 1);
      return first.width > 0 && last.width > 0 &&
          last.top === first.top && last.left < first.left;
    } catch (_) {
      return false;
    } finally {
      probe.remove();
    }
  }
  const legacyBrackets = needsBracketFix();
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
  function restore(el) {
    if (!el || !adjusted.has(el)) return;
    [el.style.unicodeBidi, el.style.textAlign] = adjusted.get(el);
    adjusted.delete(el);
  }
  function updateBrackets(el) {
    if (!legacyBrackets || !el || el.closest(protectedContent)) return;
    const code = el.matches('pre,code');
    if (mode === 'auto') {
      // Respect the nearest authored direction without changing dir or alignment.
      let node = el;
      while (node && !node.style.direction && !node.hasAttribute('dir')) {
        node = node.parentElement;
      }
      if (!node || (node.style.direction || node.dir) !== 'rtl') {
        restore(el);
        return;
      }
    } else if (!code && el.dir !== 'rtl') {
      restore(el);
      return;
    }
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
      const alignment = getComputedStyle(el).textAlign;
      el.style.unicodeBidi = 'plaintext';
      if (mode === 'rtl' && el.matches(blocks + ',pre') && alignment === 'start') {
        el.style.textAlign = 'right';
      }
    } else {
      restore(el);
    }
  }
  // Keep paired punctuation with its own script on WebViews that resolve
  // neutral characters against the surrounding paragraph. Avoid inserting
  // invisible control characters into copied text.
  const isolated = new WeakSet();
  function isolatePairs(node) {
    const parent = node.parentElement;
    if (!parent || parent.closest(protectedContent) || isolated.has(parent)) return;
    const text = node.data;
    const latin = /[a-zA-Z]/;
    const persian = /[ء-غف-يپچژکگۀی]/;
    if (!latin.test(text) || !persian.test(text)) return;
    const fragment = document.createDocumentFragment();
    let start = 0;
    let open = -1;
    for (let i = 0; i < text.length; i++) {
      const c = text[i];
      if (c === '(' || c === '[') {
        open = i;
        continue;
      }
      if (open < 0 || (c !== ')' && c !== ']')) continue;
      const left = open;
      open = -1;
      if ((text[left] === '(') !== (c === ')')) continue;
      const pair = text.slice(left, i + 1);
      const rtl = persian.test(pair);
      if (rtl === latin.test(pair)) continue;
      // Include the preceding English label in a Persian sentence so that
      // "Bus [Colloq.]" is not reordered as two independent runs.
      let first = left;
      if (!rtl) {
        while (first > start && /[a-zA-Z .-]/.test(text[first - 1])) first--;
        while (first < left && !latin.test(text[first])) first++;
        if (!persian.test(text.slice(start, first))) first = left;
      }
      fragment.appendChild(document.createTextNode(text.slice(start, first)));
      const run = document.createElement('bdi');
      isolated.add(run);
      run.dir = rtl ? 'rtl' : 'ltr';
      run.textContent = text.slice(first, i + 1);
      fragment.appendChild(run);
      start = i + 1;
    }
    if (!start) return;
    fragment.appendChild(document.createTextNode(text.slice(start)));
    parent.replaceChild(fragment, node);
  }
  function apply(el) {
    if (isolated.has(el) || el.closest('bdo')) return;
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
    }
    el.dir = mode;
    if (mode === 'rtl') updateBrackets(el);
  }
  function scan(root) {
    if (legacyBrackets && root.nodeType === 3) return isolatePairs(root);
    if (root.nodeType !== 1 || isolated.has(root)) return;
    if (root.matches(targets)) apply(root);
    root.querySelectorAll(targets).forEach(apply);
    if (!legacyBrackets) return;
    const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
    const nodes = [];
    while (walker.nextNode()) nodes.push(walker.currentNode);
    nodes.forEach(isolatePairs);
  }
  scan(document.body);
  new MutationObserver(records => {
    for (const record of records) {
      if (record.type === 'characterData') isolatePairs(record.target);
      record.addedNodes.forEach(scan);
      if (legacyBrackets && mode !== 'ltr') {
        const target = record.target;
        const parent = target.nodeType === 1 ? target : target.parentElement;
        let run = parent;
        while (run && !run.matches(runs) && !run.style.direction) {
          run = run.parentElement;
        }
        updateBrackets(run);
      }
    }
  }).observe(document.body, {childList: true, subtree: true, characterData: legacyBrackets});
})();
""";
