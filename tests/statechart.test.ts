// The compiler's own tests stay upstream, in cursor/plugins. This file tests the Quint front end.
import assert from "node:assert/strict";
import { test } from "node:test";
import { shortNames } from "../home/dot_agents/skills/statechart/scripts/frontends/quint-names.ts";
import { parseValue } from "../home/dot_agents/skills/statechart/scripts/frontends/value.ts";

const source = `module payouts { var state: int }
module twoWorkers { import payouts(WORKERS = Set(1, 2)).* }`;
const short = (tla: string) => Object.fromEntries(shortNames(tla, source, "twoWorkers"));

test("a name loses its main module and its instance module", () => {
  assert.deepEqual(short("twoWorkers_payouts_finish(twoWorkers_payouts_w_1) == TRUE\ntwoWorkers_done == TRUE"), {
    twoWorkers_payouts_finish: "finish",
    twoWorkers_payouts_w_1: "w_1",
    twoWorkers_done: "done",
  });
});

test("a generated name that would start with an underscore stays as it is", () => {
  assert.deepEqual(short("[twoWorkers_payouts___46 \\in S |-> 1]"), {});
});

test("a name stays long when its short form is taken", () => {
  assert.deepEqual(short("twoWorkers_payouts_Len == 1"), {}, "a TLA+ operator");
  assert.deepEqual(short("twoWorkers_payouts_q_init == 1\nq_init == 2"), {}, "another definition");
  assert.deepEqual(short("twoWorkers_payouts_a == 1\ntwoWorkers_a == 2"), {}, "two modules");
});

test("a sum type value with no payload reads as its name", () => {
  assert.deepEqual(parseValue('[Idle |-> [tag |-> "UNIT"]]'), { kind: "model", name: "Idle" });
  assert.deepEqual(parseValue("[Some |-> 3]"), {
    kind: "function",
    printedAs: "record",
    keys: ["Some"],
    values: [3],
  });
});
