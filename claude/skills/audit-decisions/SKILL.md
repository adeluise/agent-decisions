---
name: audit-decisions
description: "Audits the decision log (decisions.md) against the code and git history: reports which past decisions still hold, which the code now violates, which look superseded, which commits made unlogged decisions, and which entries nobody has approved. Use this whenever the user asks whether past decisions still hold, mentions decisions.md, drift, stale or outdated decisions, or ADRs, or wonders why something was built a certain way and whether that is still true. Also use it before a refactor, a dependency swap, or any large change, even if the user does not say the word \"audit\"."
allowed-tools: Read, Grep, Glob, Edit, Bash(git:*), Bash(bash *audit-decisions/scripts/*.sh)
---

# Audit decisions

Check `decisions.md` against reality in both directions: does the code still honour each logged decision, and did the code make decisions the log never recorded?

This is an exact procedure. The scripts in this skill's `scripts/` directory do the mechanical parts (listing entries, finding new commits, writing the audit marker) so the log is never parsed or edited by hand. Run each one from the project root as `bash <this skill's directory>/scripts/<name>.sh`. Run them; there is no need to read them.

The audit is read-only. It never fixes code, never rewords, reorders, or deletes an entry, and never starts the work it uncovers. Its only writes are the marker in step 7 and, after the user says yes, the edits in step 8.

## Checklist

Copy this and tick it off as you go:

```
- [ ] 1. Run list-decisions.sh
- [ ] 2. Read decisions.md in full
- [ ] 3. Give each active entry one verdict, with evidence
- [ ] 4. Run changes-since-audit.sh; find unlogged changes
- [ ] 5. Collect unreviewed entries
- [ ] 6. Print the report
- [ ] 7. Run stamp-audit.sh
- [ ] 8. Ask the closing questions that apply
```

## Steps

**1. List the active decisions.** Run `scripts/list-decisions.sh`. It prints each active entry's heading, Who, Check, and Ref, then a count of active and superseded entries. If it fails because `decisions.md` is missing, tell the user to run the scaffold-decisions skill and stop. Superseded entries are history and are not audited.

**2. Read `decisions.md` in full.** The list from step 1 is the worklist, but judging an entry needs its Why and Rejected text: what was rejected is usually exactly what a violation looks like.

**3. Log against code.** For each active entry, test its Check against the repo. Search the code with Grep and Glob; use `git log -S '<string>'` to find when a construct appeared or vanished, and `git log --oneline -- <path>` for decisions about specific files. Then give the entry exactly one verdict:

- **Holding**: the Check passes. Cite the evidence.
- **Violated**: the code contradicts a decision that is still supposed to stand. Cite the file and line, or the commit. The drift is the bug, not the decision.
- **Superseded candidate**: the project deliberately moved past the decision, but the log does not say so. Cite what replaced it.
- **Cannot verify**: the Check is `none`, there is no Check line and nothing in the repo speaks to the decision, or the evidence lives outside this repo. Say what would settle it.

Three rules keep the verdicts honest:

- *Cite or don't claim.* Every finding names a file path, symbol, or commit hash. "The retry decision holds" is not a finding; "`src/queue/retry.ts:41` still uses exponential backoff" is.
- *Absence of evidence is never a violation.* If nothing in the repo speaks to a decision, the verdict is Cannot verify, never Violated.
- *Violated and superseded are different findings.* Superseded needs evidence of a deliberate move (a replacement that is complete and intended, a commit message that says so). A change that merely contradicts the decision is a violation, however inconvenient. Never relabel one as the other.

**4. Code against log.** Run `scripts/changes-since-audit.sh`. Its first line says which range it covers: the commits since the last audit, or a fallback to recent history when there is no usable marker. From those commits, pick only the decision-shaped ones that no log entry covers:

- a dependency added, swapped, or removed
- a subsystem deleted
- a change in architecture, data model, or config strategy
- a reversal of something the repo did earlier

Ignore feature work, fixes, formatting, version bumps, and merges. Report each as an unlogged change citing its commit. Do not write entries for them here.

**5. Collect unreviewed entries.** From the step 1 list, take every active entry whose Who ends in `unreviewed`. The Who line names the agent that logged it, and its model when known. These are choices an agent made without anyone approving them, and the user should confirm or reject each.

**6. Print the report** using the template below, exactly. Leave out any section with no findings. Write findings in prose: no scores, percentages, or health grades. N and M come from the last line of step 1; K and the starting point come from step 4 (use "the start: no previous audit" when there was no marker).

```
## Decision Audit

Audited [N] active decisions ([M] superseded skipped). Checked [K] commits since [last audit date, or "the start: no previous audit"].

### Holding
- **[YYYY-MM-DD — Decision]** — [evidence]

### Violated
- **[YYYY-MM-DD — Decision]** — [the specific contradiction, with file:line or commit]

### Superseded candidates
- **[YYYY-MM-DD — Decision]** — [what replaced it]

### Cannot verify
- **[YYYY-MM-DD — Decision]** — [why, and what would settle it]

### Unlogged changes
- **[short-hash] [commit subject]** — [why it looks like a decision]

### Unreviewed entries
- **[YYYY-MM-DD — Decision]** — logged by [agent named in the Who line], not yet approved
```

Do not suggest fixes for violations unless asked; the report's job is to make the drift visible.

**7. Stamp the audit.** Run `scripts/stamp-audit.sh`. Do it every time, without asking: the marker it writes under the `# Decisions` heading is how the next audit knows which commits are new. It prints the line it wrote; mention it in half a sentence at most.

**8. Ask the closing questions** that apply, one line each, then stop:

- If there are superseded candidates: flip their Status to `superseded`?
- If there are unlogged changes: draft entries for them?

Act only on a yes. A Status flip edits only that entry's `**Status:**` line, nothing else in the file. Drafted entries use the format in the header comment of `decisions.md`, with Who set to the user's name, since they are the one approving it; show each draft in full and append only what the user accepts.
