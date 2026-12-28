---
# Source: https://github.com/cursor/plugins/blob/main/pstack/skills/why/SKILL.md
name: why
description: "Investigate why code has the shape it does, from commits, PRs, tickets, docs, and chat, and return a cited read. Use for 'why does this code do X', 'where did this number come from', or before changing unexplained code. Use how for runtime."
---

# Why

Answer from the record, not from the code. Code shows what it does. Only something an author wrote shows why, so code is never evidence of its own intent.

## Investigate

1. **Anchor.** Find the lines, then the commits and PRs that introduced them and each later change to them. The latest commit is often not the one that made the decision. Follow the history back through renames and imports.

   ```bash
   git blame -L <start>,<end> <file>
   git log --follow -p -- <file>
   gh pr view <number> --json title,body,comments,reviews,closingIssuesReferences
   ```

2. **Widen.** Search the other sources that this session has a tool for: issue tracker, long-form docs, team chat, infrastructure observability, error tracking, and analytics warehouse. Search by symbol, PR number, ticket ID, and the date window around the change. Stop when an author's own words answer the question. When the trail stays thin, search every source that you have, one subagent for each in parallel. For a threshold or a limit, compare the number with the data from just before the change.

3. **Test the user's guess.** A reason in the question ("I assume it's for performance") is a hypothesis. Say what the record supports and what it does not.

## Answer

Lead with the answer and how sure you are. Then give:

- **What we found.** What authors wrote, each claim with its commit, PR, ticket, URL, or `file:line`. When sources disagree, show both.
- **What we infer.** Each inference with its evidence, in hedged words ("likely", "suggests"). Keep "because" and "was designed to" for cited claims. When several stories fit, list them and do not pick a winner.
- **What we don't know.** Each open question by name, and who could answer it.
- **Sources consulted.** One line for each of the seven sources: source control and the six in step 2. Give what you searched and what came back, or `skipped` with the reason, for example no tool in this session. A search that finds nothing is a result.

"The record does not say" is a good answer. The reader acts on a confident guess, so never fill a gap with one. If the user plans to change the code, close with what to preserve, what is safe to change, and what stays at risk while a gap is open.
