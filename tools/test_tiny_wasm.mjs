// Run with Node 20+ and optionally pass a local copy of the pinned WASM.
import assert from 'node:assert/strict';
import {createHash} from 'node:crypto';
import {readFile} from 'node:fs/promises';
import {runInNewContext} from 'node:vm';

const dir = new URL('../lib/services/tinytranslate/', import.meta.url);
const script = (await readFile(new URL('script.dart', dir), 'utf8')).split('"""')[1];
const revision = '7a5531ca12c0712394664dd7dc9f94d888c9a6c5';
const url = `https://raw.githubusercontent.com/dkaraush/tinytranslate/${revision}/web/tinytranslate.wasm`;
const wasm = process.argv[2] ? await readFile(process.argv[2])
    : Buffer.from(await (await fetch(url)).arrayBuffer());
assert.equal(createHash('sha256').update(wasm).digest('hex'),
    '5a2e29b465efa84a70d56aac423413a29eae94b0792b2686c248ba5b80af645b');

async function check(input, message, retry) {
  const failure = new WebAssembly.CompileError(message);
  const loaded = new Error('module ready');
  let calls = 0;
  const context = {
    self: {},
    fetch: async name => {
      if (name === 'core.ttpack.gz') throw loaded;
      assert.equal(name, 'tinytranslate.wasm');
      return new Response(input);
    },
    WebAssembly: {
      CompileError: WebAssembly.CompileError,
      async instantiate(bytes, imports) {
        if (++calls === 1) throw failure;
        assert.equal(bytes.length, wasm.length);
        const expected = Buffer.from(wasm);
        let matches = 0;
        for (let type = 0; type < 5; type++) {
          const pattern = Buffer.from([17, 128 + type, 128, 128, 128, 0, 128, 128, 128, 128, 0]);
          for (let i = expected.indexOf(pattern); i >= 0; i = expected.indexOf(pattern, i + 11)) {
            expected.set([0, 1, 1, 1, 1], i + 6);
            matches++;
          }
        }
        assert.equal(matches, 66);
        assert.deepEqual(Buffer.from(bytes), expected);
        return WebAssembly.instantiate(bytes, imports);
      },
    },
  };
  const batch = runInNewContext(script + '\ntranslateBatch', context);
  await assert.rejects(batch({}), error => error === (retry ? loaded : failure));
  assert.equal(calls, retry ? 2 : 1);
}

const legacy = 'expected table index 0, found 0';
await check(wasm, legacy, true);
await check(wasm, 'unsupported instruction', false);
await check(wasm.subarray(1), legacy, false);
const fewer = Buffer.from(wasm);
fewer[12903] = 0;
await check(fewer, legacy, false);
const more = Buffer.from(wasm);
more.set(wasm.subarray(12903, 12914), 0);
await check(more, legacy, false);
console.log('PASS: real WASM retry, unrelated error, size mismatch, 65 and 67 matches');
