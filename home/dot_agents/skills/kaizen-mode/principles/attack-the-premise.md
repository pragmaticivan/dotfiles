<!-- Source: https://github.com/cursor/plugins/blob/main/pstack/skills/principle-attack-the-premise/SKILL.md -->

# Attack the Premise

*Apply when two or more fixes that share one premise have failed the same check. Test the premise before you write another fix that assumes it.*

When fixes keep failing the same check, suspect what they share, not the fixes.

- **Write the premise down.** It is the one sentence that every failed fix assumed.
- **Test it before the next fix.** Find an observation that comes out differently if the premise is false, and make it. Look at where the failures fall, not only at how many there are.
- **If the evidence contradicts it, find what the failures share that it did not predict.** When one part always loses, change what puts it there. Do not add a mechanism that cleans up after it.

You skipped this principle when a third fix started before the premise was written down and tested.
