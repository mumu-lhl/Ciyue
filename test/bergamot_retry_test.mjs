// Run with node --test test/bergamot_retry_test.mjs
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";
import vm from "node:vm";

const script = readFileSync(new URL("../lib/services/bergamot/bergamot_script.dart", import.meta.url), "utf8").split('"""')[1];

for (const failures of [0, 1, 2]) {
  test(`Bergamot retries a rejected batch at most once (${failures} failures)`, async () => {
    const attempts = [];
    let closed = 0;
    class Worker {
      terminate() { closed++; }
      postMessage({ id, name, args }) {
        let result, error;
        if (name === "loadTranslationModel") this.lex = args[1].shortlist;
        if (name === "translate") {
          attempts.push(this.lex);
          const texts = Array.from(args[0].texts, entry => entry.text);
          assert.deepEqual(texts, ["و چنانچه به آنها اعتماد شود", "سلام"]);
          if (attempts.length <= failures) error = { message: "decode" };
          else result = texts.map(text => ({ target: { text } }));
        }
        this.onmessage({ data: { id, result, error } });
      }
    }
    const window = {};
    vm.runInNewContext(script, {
      window, Worker, fetch: async path => ({ ok: true, arrayBuffer: () => path }),
    });
    const output = window.runModel("fa", "en", ["و چنانچه به آنها اعتماد شود", "سلام"],
      { model: "model", vocab: "vocab", lex: "lex" });
    if (failures === 2) await assert.rejects(output, /decode/);
    else assert.equal((await output).length, 2);
    assert.deepEqual(attempts, failures ? ["lex", null] : ["lex"]);
    assert.equal(closed, failures ? 1 : 0);
  });
}
