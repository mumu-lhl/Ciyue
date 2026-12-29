"""Run with Python, Playwright and Chromium. No network or model download."""
import gzip
import shutil
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import Thread
from pathlib import Path
from playwright.sync_api import sync_playwright

script = (Path(__file__).resolve().parents[1] /
          'lib/services/tinytranslate/script.dart').read_text().split('"""')[1]
# Only replace the native ABI. Use the actual browser worker and fetch API.
fixture = """
WebAssembly.instantiate = async bytes => {
  if (bytes[0] !== 42) throw Error('runtime');
  const memory = new WebAssembly.Memory({initial:1});
  const heap = new Uint8Array(memory.buffer);
  let address = 32, word, iteration;
  function check(p,n,key) {
    if (n !== 1 || heap[p] !== key)
      throw Error('wrong compressed asset ' + key);
  }
  return {instance:{exports:{
    memory,
    tinytranslate_alloc(n) {address += n; return address-n;},
    tinytranslate_dealloc() {},
    tinytranslate_core_load(p,n) {check(p,n,1); return 1;},
    tinytranslate_load(core,...args) {
      for(let i=0;i<4;i++) check(args[2*i],args[2*i+1],2+i);
      return 2;
    },
    tinytranslate_stream_new(model,p,n) {
      word = new TextDecoder().decode(heap.slice(p,p+n));
      iteration = 0;
      return 3;
    },
    tinytranslate_stream_next() {
      if (++iteration > 2) return 0;
      const text = iteration === 1 ? 'تر' : 'ترجمه ' + word;
      heap.set(new TextEncoder().encode(text+'\\0'), 4096);
      return 4096;
    },
    tinytranslate_stream_free() {}
  }}};
};
"""
assets = {'/': '<script src="/local.js"></script>',
          '/local.js': fixture + script, '/tinytranslate.wasm': b'*'}
for i, key in enumerate(['core', 'en', 'en_in', 'fa', 'fa_out'], 1):
    assets['/' + key + '.ttpack.gz'] = gzip.compress(bytes([i]))


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        body = assets.get(self.path)
        if body is None:
            self.send_error(404)
            return
        self.send_response(200)
        mime = {'/': 'text/html', '/local.js': 'application/javascript'}
        self.send_header('Content-Type', mime.get(self.path, 'application/octet-stream'))
        if self.path.endswith('.gz'):
            self.send_header('Content-Encoding', 'gzip')
        self.end_headers()
        self.wfile.write(body.encode() if isinstance(body, str) else body)


with ThreadingHTTPServer(('127.0.0.1', 0), Handler) as server, sync_playwright() as pw:
    Thread(target=server.serve_forever, daemon=True).start()
    browser = pw.chromium.launch(executable_path=shutil.which('chromium'))
    page = browser.new_page()
    page.goto(f'http://127.0.0.1:{server.server_port}/')
    page.evaluate("""() => {
      window.stopped = 0;
      const stop = Worker.prototype.terminate;
      Worker.prototype.terminate = function() { stopped++; stop.call(this); };
    }""")
    batch = ['one\r\n\r\ntwo', '', '  ', 'three\n']
    result = page.evaluate("s => runModel('en','fa',s)", batch)
    assert result == ['ترجمه one\r\n\r\nترجمه two', '', '  ', 'ترجمه three\n'], result
    assert page.evaluate('stopped') == 1
    del assets['/fa_out.ttpack.gz']
    error = page.evaluate("() => runModel('en','fa',['x']).catch(e => e.message)")
    assert 'Missing model component' in error, error
    assert page.evaluate('stopped') == 2
    for target, decomposed, composed in [
        ('th', 'น้\u0e4d\u0e32', 'น้ำ'),
        ('lo', 'ນ້\u0ecd\u0eb2', 'ນ້ຳ'),
    ]:
        assets[f'/{target}.ttpack.gz'] = gzip.compress(bytes([4]))
        assets[f'/{target}_out.ttpack.gz'] = gzip.compress(bytes([5]))
        output = page.evaluate(
            "([target, text]) => runModel('en', target, [text])",
            [target, decomposed],
        )
        assert output == ['ترجمه ' + composed], output
    browser.close()
    server.shutdown()
    print('PASS: compressed assets, cumulative output, batch order, whitespace, cleanup')
