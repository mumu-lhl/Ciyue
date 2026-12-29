/// Only model assets travel over loopback. Text and results stay inside
/// the JS bridge and the model worker.
const bergamotScript = r"""
class DecodeError extends Error {}
let worker, sequence = 0, pair;
function invoke(name, ...args) {
  return new Promise((resolve, reject) => {
    const id = ++sequence;
    worker.onerror = event => reject(Error(event.message));
    worker.onmessage = ({data}) => {
      if (data.id !== id) return;
      if (!data.error) return resolve(data.result);
      const Failure = data.error.name === 'BergamotDecodeError' ? DecodeError : Error;
      reject(new Failure(data.error.message));
    };
    worker.postMessage({id, name, args});
  });
}
async function read(path) {
  const r = await fetch(path, {cache:'no-store',credentials:'omit'});
  if (!r.ok) throw Error('Missing language data');
  return r.arrayBuffer();
}
async function run(from, to, texts, files, fullVocabulary) {
  const code = from + to;
  if (pair !== code) {
    if (worker) worker.terminate();
    pair = null;
    worker = new Worker('translator-worker.js');
    await invoke('initialize', {cacheSize: 128});
    const vocabs = files.vocab ? [files.vocab] : [files.srcvocab, files.trgvocab];
    await invoke('loadTranslationModel', {from,to}, {
      model:await read(files.model), shortlist:fullVocabulary ? null : await read(files.lex),
      vocabs:await Promise.all(vocabs.map(read))
    });
    pair = code;
  }
  return invoke('translate', {
    models:[{from,to}], texts:texts.map(text => ({text,html:false,qualityScores:false}))
  }).catch(error => {
    // Older Android WebViews can reject a valid sentence during decoding.
    // Retry once in a clean worker without the lexical shortlist.
    if (fullVocabulary || !(error instanceof DecodeError)) throw error;
    pair = null;
    return run(from, to, texts, files, true).catch(() => {
      pair = null;
      throw error;
    });
  });
}
window.runModel = async function(from, to, texts, files) {
  const result = await run(from, to, texts, files, false);
  return result.map(item => item.target.text);
};
""";

/// The pinned 0.4.9 worker serializes only name, message and stack. Mark
/// exceptions at the native translation boundary before cloneError runs.
const bergamotWorkerHook = r"""
{
  const initialize = worker.initialize.bind(worker);
  worker.initialize = async function(options) {
    await initialize(options);
    const service = this.service;
    const translate = service.translate.bind(service);
    service.translate = function(...args) {
      try {
        return translate(...args);
      } catch (cause) {
        const error = new Error(cause?.message ?? String(cause));
        error.name = 'BergamotDecodeError';
        throw error;
      }
    };
  };
}
""";
