---
# Source: https://github.com/cursor/plugins/tree/aa9d1df/pstack/skills/statechart (TLA+ half, with a Quint front end)
name: statechart
description: "Check a Quint or TLA+ model with TLC and draw it as a Mermaid state chart that marks each broken rule and the shortest path to it. Use for /statechart, 'draw this model', 'show me the counterexample', or a .qnt file that a person must understand."
---

# Statechart

Draw how a checked model moves between states, in the words of the person who reads it.

## Run

```sh
<skill dir>/scripts/statechart MODEL.qnt --main MODULE --invariant A,B [--temporal C] [--view FILE] --out DIR
<skill dir>/scripts/statechart SPEC.tla [--config FILE] [--view FILE] --out DIR
```

- Put `--out` in a scratch folder outside the repo. The folder must be new or empty.
- The command needs Node 22.18 or later, Java, and `quint` on `PATH` for a Quint model. It uses the TLC that Quint downloads. If TLC is missing, run `quint verify` one time.
- Exit 0 means that each rule holds. Exit 1 means that a rule breaks. Exit 2 means that the check did not run, and no output exists.

The command writes `report.md`, `tlc.out`, and usually `chart.mmd`.

## Write the view

Without a view, each box shows the raw state. Write a `--view FILE` module (`.mjs`) for each chart that a person reads. Run one time without a view first, and read the variable and action names in `report.md`.

```js
export const title = "Two workers, one payout";
export const state = (v) => Object.values(v.state.pc).sort().join(" + ");
export const group = (v) => v.state.status;
export const colors = { pending: "blue", claimed: "yellow", paid: "teal" };
export const step = (action, from, to) => (action.startsWith("sendTransfer") ? "sends the transfer" : action);
```

- `vars` uses the names from the Quint source. A sum type value with no payload, such as `Idle`, is the string `"Idle"`. A set is an array. A map is an object. A list is an object with keys from 1.
- `action` is the name that TLC prints. It can have arguments, for example `sendTransfer(1)`.
- `state()` returns a string for a flat chart, an array for parent states, or an object with one key for each parallel region.
- `group()` gives the color of a box. A box has no color when its model states are in different groups.
- `colors` can use `blue`, `orange`, `purple`, `yellow`, `teal`, `tan`, and `pink`.
- Use the words of the reader in each label. Do not use variable names or action names.

Try for 20 arrows or fewer. Merge states that behave the same in `state()`. If the chart is still too busy, return `null` from `step()` to hide a step, and obey these rules:

- Never hide a step on a bug path. Never merge states that break different rules.
- Keep each box reachable from a start box.
- Hide all the steps behind an arrow, or none of them.
- List the hidden steps in the reply.

## Read the result

- `breaks` marks a box where each model state breaks a rule. `mayBreak` marks a box where only some do.
- The chart limit is 500 states. Above it, the command draws only the bug paths, and draws no chart when each rule holds. It still checks each rule. Decrease the constants of the model to see the full chart.
- After the first broken rule, later runs stop at 100,000 states. A rule under "Rules not checked" has no result. Run that rule alone to get one.
- For a Quint model, the command does not report a state with no next step, the same as `quint verify --backend tlc`.
- A temporal property that says "this must occur" breaks when the model can stop forever. If the report says "The run stops in ... forever", look for a missing fairness assumption in the property before you call it a bug.

## Hand off

Give the reader these items:

1. The chart, as a `mermaid` code block.
2. For each broken rule, one plain sentence for the rule and the numbered path from `report.md`.
3. The bounds of the model, what it does not include, and each step that the view hides.
4. The command that makes the chart again.

When the model describes code, replay each bug path against the real code, one step for each action. If a step cannot occur in the code, the model is wrong.

Make an SVG only when the reader asks for an image. Follow `references/render.md`.
