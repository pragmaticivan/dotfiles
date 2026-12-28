### Shipping

**You own what lands. Verify each PR independently, land only the verified run from the root, then keep your hands off the stack.** For "land the stack", "ship it", or the second half of a stack that **Babysit** already drove to green.

This is the half after `playbooks/babysit.md`. Babysit makes a stack mergeable. Shipping decides what is actually safe to merge, then lands it. Green is not safe, and the gap between those two words is where this playbook lives.

1. **Verify every PR independently before you land anything.** One subagent per PR, not batched, each a remote agent, each exercising the real surface (a browser session or the CLI itself, as the change demands) against parent versus head. Each returns `PASS`, `PASS+NOTES` or `FAIL` and posts that verdict on its own PR so the record outlives the chat. Safe means a verdict from an agent that did not write the code. CI green is not a verdict, and an approving bot review is not a verdict.
2. **Land only the contiguous verified run rooted at the bottom.** Walk up from the lowest unmerged PR and stop at the first one without a passing verdict, where both `PASS` and `PASS+NOTES` pass. A verified PR sitting above an unverified one is not landable, because merging it would pull the gap in underneath it. Report the ceiling as a PR number and say what breaks the chain.
3. **Re-check that the verdicts still describe the code.** A restack rewrites every SHA above it and silently invalidates every verdict without touching a single check. Compare `git patch-id` at the verdict SHA against the current head before trusting an older verdict, and re-verify anything that actually drifted. Twenty-one verdicts went stale this way in one run with no signal at all.
4. **Land the run with one stack merge.** `gh stack merge` merges the ceiling PR and every unmerged PR below it, all or none. Name the ceiling PR, because a bare command merges the whole stack.
   ```bash
   gh stack merge <ceiling-pr> --yes
   ```
   If the PRs are not a GitHub stack yet, link them with `gh stack link`. If stacked PRs are not enabled on the repository (exit code 9), merge the bottom PR with `gh pr merge`, make sure that the next PR's base is trunk (`gh pr edit <n> --base <trunk>` if GitHub did not move it), repeat step 3 for that PR, and continue to the ceiling.
5. **Never enable GitHub auto-merge on a stack.** Only the root targets protected trunk. A child targets its unprotected parent branch, so GitHub would merge it into the parent immediately and collapse the stack. If an earlier agent armed it, disarm it with `gh pr merge <n> --disable-auto` and confirm that the field is off.
6. **While the merge runs, leave the stack alone.** No sync, no rebase, and no pushes. With a merge queue, watch with `scripts/watch-pr/watch-pr --queued-stack --stack-prs <bottom-to-top>` under `/loop` until it reports `COMPLETE` at the ceiling. `ADVANCE` is progress. A base that moves to trunk when its parent merges is expected. If the queue stalls, find the cause before you change anything.
7. **Stop at the ceiling.** When the verified run is merged, report what landed, what the next unverified PR is, and what verifying it would take. Extending the run is a new pass through step 1, not a judgment call you make at 3am.

**Reply:** the verified run and its ceiling, each PR's verdict and who produced it, what landed and how you confirmed it, and what the next gap needs.
