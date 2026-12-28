---
# Source: https://github.com/cursor/plugins/blob/main/pstack/skills/architect/SKILL.md
name: architect
description: "Sketch types, signatures, and module boundaries before code, then stay in the loop while the implementation fills them in. Use for /architect, a design before code, or a change that crosses a function or module boundary."
---

# Architect

Settle the shape before you write the code. The output is a sketch: types, signatures, and module boundaries, with `not implemented` bodies.

1. **Ground.** Trace every system the change touches, and name the files, types, and rules that constrain it. If the design moves ownership or layering, run the **why** skill on the current shape first. For greenfield work, say that there is nothing to ground in.

2. **Sketch two shapes.** Make them different in structure, for example in who owns the state or the policy. Two versions of one shape do not count, and a small task is not a reason to skip the second. The exception is a shape that is already fixed, such as a new resource that mirrors an existing one. Then sketch the one, and tell the user in the reply that you skipped the comparison and why, for example "I skipped the second design because the refund job copies the payout job, so the shape is already fixed". Say it also when you go straight to the code, because a silent skip looks like a missed step. For each shape, write the caller's code first and derive the types from it.

   Run the **swarm** skill in compete mode instead when the design is large, contested, or costly to reverse. Give each runner this file and the grounding.

3. **Screen and pick.** Check both shapes against [`references/design-red-flags.md`](references/design-red-flags.md) and say what you found. Pick the one where each piece of state has one owner, each task has one way to do it, and callers need to know the least.

4. **Present.** Give the problem, the caller's code, the sketch, the shape that lost and why, the tradeoffs you accept, and the open questions. Then implement, unless the user asked only for a design or asked to approve it first.

5. **Implement against the sketch.** When the code needs something the sketch does not have, say so and find out which one is wrong.

6. **Redesign when workarounds repeat.** The signs are the same workaround in unrelated code, casts and escape hatches, a lock that the sketch said you did not need, or callers that must know internal rules. Return to step 2 with what you learned as a constraint. One odd case does not condemn a design.
