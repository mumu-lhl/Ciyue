// Run with node --test test/bergamot_retry_test.mjs
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import test from "node:test";
import vm from "node:vm";

const [, script, , hook] = readFileSync(
  new URL("../lib/services/bergamot/bergamot_script.dart", import.meta.url), "utf8",
).split('"""');

const texts = ["و چنانچه به آنها اعتماد شود", "سلام"];
const translations = ["and if they are trusted", "hello"];

function simulate(failures) {
  const attempts = [];
  let closed = 0;
  class Worker {
    terminate() { closed++; }
    postMessage({ id, name, args }) {
      const failure = failures[closed];
      if (name === "loadTranslationModel") {
        this.lex = args[1].shortlist;
        if (failure === "load") {
          this.onmessage({ data: { id, error: { message: "load failed" } } });
          return;
        }
      }
      let result, error;
      if (name === "translate") {
        attempts.push(this.lex);
        assert.deepEqual(Array.from(args[0].texts, entry => entry.text), texts);
        if (failure === "worker") return this.onerror({ message: "worker failed" });
        if (failure === "send") throw Error("send failed");
        if (failure === "decode") {
          error = { name: "BergamotDecodeError", message: "decode " + closed };
        } else if (failure === "reply") {
          error = { name: "Error", message: "decode 0" };
        } else {
          result = translations.map(text => ({ target: { text } }));
        }
      }
      this.onmessage({ data: { id, result, error } });
    }
  }
  const window = {};
  vm.runInNewContext(script, {
    window, Worker, fetch: async path => ({ ok: true, arrayBuffer: () => path }),
  });
  const output = window.runModel("fa", "en", texts, {
    model: "model", vocab: "vocab", lex: "lex",
  });
  return { output, attempts, closed: () => closed };
}

for (const retry of [false, true]) {
  test("preserves translated text and order, retry=" + retry, async () => {
    const run = simulate(retry ? ["decode"] : []);
    assert.deepEqual(Array.from(await run.output), translations);
    assert.deepEqual(run.attempts, retry ? ["lex", null] : ["lex"]);
    assert.equal(run.closed(), retry ? 1 : 0);
  });
}

for (const failure of ["worker", "reply", "send", "load"]) {
  test("no retry on " + failure + " failure", async () => {
    const run = simulate([failure]);
    await assert.rejects(run.output, failure === "reply" ? /decode 0/ : new RegExp(failure + " failed"));
    assert.deepEqual(run.attempts, failure === "load" ? [] : ["lex"]);
    assert.equal(run.closed(), 0);
  });
}

for (const failure of ["decode", "worker", "load"]) {
  test("preserves first decode error after failed recovery: " + failure, async () => {
    const run = simulate(["decode", failure]);
    await assert.rejects(run.output, /decode 0/);
    assert.deepEqual(run.attempts, failure === "load" ? ["lex"] : ["lex", null]);
    assert.equal(run.closed(), 1);
  });
}

test("worker marks only exceptions from the native translator", async () => {
  const worker = {
    async initialize() {
      this.service = {
        translate(text) {
          if (!text) throw Error("bad input");
          return text;
        },
      };
    },
  };
  vm.runInNewContext(hook, { worker });
  await worker.initialize();
  assert.equal(worker.service.translate("hello"), "hello");
  assert.throws(() => worker.service.translate(""), {
    name: "BergamotDecodeError", message: "bad input",
  });
});
