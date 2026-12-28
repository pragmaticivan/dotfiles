### Eval

**You own the experiment design. Plan, blind, run, synthesize.** Scale the design to the change. A mechanical fix needs no eval, and a control that cannot change the decision to ship is waste.

Evals test how a change affects agent behavior before promoting it: a new skill variant, a structural change, a prompt tweak. The failure mode is the observer effect. An agent that knows it's being evaluated behaves differently, so candidates must run blind.

**Non-negotiables for blinding:**

- No `eval`, `test`, `judge`, `experiment`, `rubric`, `score`, `compare`, `benchmark`, `candidate`, or `arena` in any directory, file, or prompt the candidate sees.
- The candidate prompt looks like an organic user request. State the goal, not the meta. "build me a small todo cli" not "show me how you follow the principles chain".
- No chain-eliciting cues. Don't ask the candidate to list which skills, principles, or files they applied; that meta-prompt inflates citation behavior. Ask for design notes generally and grade chain-following from code shape, not self-report.
- Sanitize directory and slug names. Use project-shaped names a user might pick, not labels like `candidate-1` or `agent-a`.
- Don't tell the candidate other candidates exist.
- The judge can know it's judging but sees outputs by sanitized label only, never by model name.
- Comparing two variants: one judge scores both sets in a single pass on one scale, blind to which set each came from. Two judge runs with different prompts don't compare, the calibration drifts. For pairwise judging, run two passes with the A/B order swapped, count a flipped verdict as a tie, and check whether the winners are only longer.

**Steps:**

1. **Frame, and set the bar before you run.** Write down the variant, the unmodified control, the tasks, the checks, the rule for excluding a run, and the result that ships the variant. Give both arms the same `(task, model)` cells. Add a task that the edit must not affect when the edit could trigger too often. For an edit with several parts, also run it with one part removed, so a dead part does not ship. Write script checks first, and a rubric of 3-6 concrete criteria only for what a judge must score. Hold both back from candidates.
2. **Set up sanitized environments.** Per-candidate working dir with the variant in place. Plant any context an organic task would have: a project skeleton, the skills the candidate would naturally read.
3. **Author organic prompts.** What a user would type. No leakage of what's being measured. Run the control once first. A task that it always passes or always fails cannot separate the arms.
4. **Spawn N parallel candidates** on different models per the **swarm** skill's Phase B (compete mode). Each works in its own sanitized dir; same prompt to each. Run at least two trials in each cell, and three when an earlier run of the same case swung. Report the spread, and call a gap inside the noise inconclusive.
5. **Run the script checks, then spawn one blinded judge** on a different model family per the **swarm** skill's Phase C (compete mode). Judge sees outputs by sanitized label and the rubric, never a model name. Skip the judge when the script checks decide the result.
6. **Verify the chain from transcripts, not self-report.** Read each candidate's local transcript under the active workspace's `agent-transcripts/` directory (the system prompt names this path). Do not glob across `~/.claude/projects/*/`; that crosses workspace boundaries and reads private chats from unrelated projects. Look at which files each candidate actually opened. Citing a principle is not reading its `principles/` file, and reading it is not applying it. Grade chain-following from the files it really read plus the shape of the code, never from the candidate's own claims. Make sure that each variant run opened the variant, and that no control run read it, the git history, or another run. When a run drops out or did not follow the variant, report the totals over all assigned runs first.
7. **Read every candidate output yourself** end to end. Compare to the judge's verdict. Disagreement means a model is biased or the rubric is ambiguous. When the output is prose or judgment, show the user blinded control and variant pairs. Synthesize.

**Reply:** variant under test, checks and rubric, per-candidate notes, judge's verdict, your synthesis, and a recommendation for whether to promote, trim, or reject the variant.
