/// Single-threaded TinyTranslate C ABI. A fresh worker owns all WASM memory
/// for one batch, including the core and pair, even on failure.
const tinyScript = r"""
if (typeof window !== 'undefined') {
  window.runModel = async (source, target, sentences) => {
    const worker = new Worker('local.js');
    try {
      return await new Promise((resolve, reject) => {
        worker.onmessage = ({data}) => data.error ? reject(Error(data.error)) : resolve(data);
        worker.onerror = () => reject(Error('TinyTranslate worker failed'));
        worker.postMessage({source, target, sentences});
      });
    } finally { worker.terminate(); }
  };
} else {
  self.onmessage = async ({data}) => {
    try { self.postMessage(await translateBatch(data)); }
    catch (e) { self.postMessage({error: String(e)}); }
  };
}

async function translateBatch({source, target, sentences}) {
  async function read(name) {
    const r = await fetch(name, {credentials: 'omit', cache: 'no-store'});
    if (!r.ok) throw Error('Missing model component');
    return new Uint8Array(await r.arrayBuffer());
  }
  const {instance} = await WebAssembly.instantiate(await read('tinytranslate.wasm'), {});
  const x = instance.exports;
  function put(bytes) {
    const p = x.tinytranslate_alloc(bytes.length);
    if (!p) throw Error('Allocation failed');
    new Uint8Array(x.memory.buffer).set(bytes, p);
    return [p, bytes.length];
  }
  const error = put(new Uint8Array(256));
  const shared = put(await read('core.ttpack.gz'));
  const core = x.tinytranslate_core_load(...shared, ...error);
  x.tinytranslate_dealloc(...shared);
  if (!core) throw Error('Invalid core');
  const parts = [];
  for (const key of [source, source+'_in', target, target+'_out']) {
    parts.push(put(await read(key+'.ttpack.gz')));
  }
  const model = x.tinytranslate_load(core, ...parts.flat(), ...error);
  for (const part of parts) x.tinytranslate_dealloc(...part);
  if (!model) throw Error('Invalid pair');
  const encoder = new TextEncoder(), decoder = new TextDecoder();
  function translate(text) {
    if (!text.trim()) return text;
    const input = put(encoder.encode(text));
    const stream = x.tinytranslate_stream_new(model, ...input, 1, 4, 0);
    if (!stream) throw Error('Cannot start translation');
    let result = '';
    try {
      for (;;) {
        const p = x.tinytranslate_stream_next(stream);
        if (!p) break;
        const memory = new Uint8Array(x.memory.buffer);
        const end = memory.indexOf(0, p);
        if (end < p) throw Error('Invalid translation');
        result = decoder.decode(memory.subarray(p, end));
      }
    } finally {
      x.tinytranslate_stream_free(stream);
      x.tinytranslate_dealloc(...input);
    }
    if (!result.trim()) throw Error('Empty translation');
    return result;
  }
  return sentences.map(text => text.split(/(\r?\n)/).map(translate).join(''));
}
""";
