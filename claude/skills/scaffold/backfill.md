# Backfill

Seed a freshly created `decisions.md` from the repo's git history. The user accepted the offer in scaffold rule 3 — you are here because they said yes.

The point is a decision log that starts with real history instead of an empty file. It is not a changelog. Most commits are not decisions.

## Rules

0. **Scan bounded history, and say what the bound was.** Read the last 100 commits or the last 6 months, whichever is smaller: `git log --oneline -100 --since="6 months ago"`. Do not widen it. State the bound in your output — "scanned the last N commits, back to YYYY-MM-DD" — so the user knows the log is seeded, not complete.

1. **Start from the log, drill in selectively.** Use `--oneline` to find candidates, then `git show --stat <hash>` on the handful that look decision-shaped. Do not read every diff in the range.

2. **Look for decision-shaped changes.** A dependency added, swapped, or removed. A subsystem deleted. A change in architecture, data model, or config strategy. A reversal of something the repo did earlier. Ignore feature work, fixes, formatting, dependency bumps, and merges.

3. **Propose at most 10 entries.** If more qualify, keep the ones that closed the biggest doors and say how many you passed over. Fewer is fine — three real decisions beat ten padded ones.

4. **Date by commit date, never today.** The entry heading takes the date of the commit that made the decision, `YYYY-MM-DD`.

5. **Cite the commit.** Every entry names the short hash it came from, in the Ref line.

6. **Never invent rationale.** Use only what the commit message or the diff actually shows. If the why isn't recorded, either write `rationale not recorded; inferred from diff` in the Why line, or drop the candidate. Do not reconstruct a plausible story.

7. **`Rejected:` only when evidenced.** A removed dependency, a deleted implementation, a message that names the alternative — those are evidence. Otherwise omit the Rejected line entirely rather than guessing.

8. **Every entry is `**Status:** active`.** These are being read into the log for the first time; auditing them is the audit skill's job, not yours.

9. **Present everything, write only what's approved.** Show all proposed entries in full and let the user cut. Then append the approved ones to `decisions.md` in chronological order, oldest first, so the log reads forward. Write nothing if the user approves nothing.

## Entry format

```markdown
### YYYY-MM-DD — [Decision title]
**Status:** active
**Who:** unknown, backfilled
**Why:** [What the commit message and diff show drove it]
**Rejected:** [Only if the history actually evidences it]
**Check:** [Only if the diff makes it obvious, e.g. a removed dependency stays out of the manifest; otherwise "none"]
**Ref:** backfilled from `<short-hash>`
```

## Execution order

1. Run `git log --oneline -100 --since="6 months ago"` and note the bound you actually got — commit count and oldest date
2. Pick decision-shaped candidates from the log
3. Run `git show --stat <hash>` on those candidates only, to confirm what changed
4. Drop candidates whose rationale can't be supported from the message or diff, unless the entry says so outright
5. Draft at most 10 entries in the format above, dated by commit date
6. Present all of them, with the scan bound stated up front, and ask which to keep
7. Append the approved entries to `decisions.md` in chronological order, oldest first
