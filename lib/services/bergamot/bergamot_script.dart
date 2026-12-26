/// Only model assets travel over loopback. Text and results stay inside
/// the JS bridge and the model worker.
const bergamotScript = r"""
let worker, sequence = 0, pair;
function invoke(name, ...args) {
  return new Promise((resolve, reject) => {
    const id = ++sequence;
    worker.onerror = event => reject(Error(event.message));
    worker.onmessage = ({data}) => {
      if (data.id !== id) return;
      if (data.error) reject(Error(data.error.message));
      else resolve(data.result);
    };
    worker.postMessage({id, name, args});
  });
}
async function read(path) {
  const r = await fetch(path, {cache:'no-store',credentials:'omit'});
  if (!r.ok) throw Error('Missing language data');
  return r.arrayBuffer();
}
window.runModel = async function(from, to, texts, files) {
  const code = from + to;
  if (pair !== code) {
    if (worker) worker.terminate();
    pair = null;
    worker = new Worker('translator-worker.js');
    await invoke('initialize', {cacheSize: 128});
    const vocabs = files.vocab ? [files.vocab] : [files.srcvocab, files.trgvocab];
    await invoke('loadTranslationModel', {from,to}, {
      model:await read(files.model), shortlist:await read(files.lex),
      vocabs:await Promise.all(vocabs.map(read))
    });
    pair = code;
  }
  const result = await invoke('translate', {
    models:[{from,to}], texts:texts.map(text => ({text,html:false,qualityScores:false}))
  });
  return result.map(item => item.target.text);
};
""";
