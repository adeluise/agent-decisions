---
name: scaffold
description: "Sets up the decision log (decisions.md) in a project and offers to seed it from git history. Use when starting to track decisions in a project, or when the user wants a decision log the agent maintains and audits."
allowed-tools: Read, Write, Bash(git:*)
---

# Scaffold

Create `decisions.md` in the project root. That file is the whole setup: the plugin's session-start hook finds it and does the rest.

## Existing file

!`[ -f decisions.md ] && echo "DECISIONS_EXISTS" || echo "DECISIONS_MISSING"`

## Rules

0. **Ask nothing before acting.** Check what exists and create what's missing. The backfill offer in rule 3 is the only question, and it comes after the file is written.
1. **Never overwrite.** If `decisions.md` exists, leave it alone, say so, and stop.
2. **Create nothing else.** No other files, no edits to `CLAUDE.md`, `.gitignore`, or settings.
3. **Offer the backfill once, at the very end.** Only if `decisions.md` was created this run and `git rev-list --count HEAD` is 5 or more. Ask once: backfill `decisions.md` from git history? On yes, read `backfill.md` in this skill's directory and follow it. On no, stop. If the repo has fewer than 5 commits or isn't a git repo, skip the offer silently.

## File contents

### `decisions.md`

```markdown
<!-- Append-only log of decisions: why each big choice was made, what was rejected, and how to check it still holds.

Entry format:

### YYYY-MM-DD — [The decision, as a short statement]
**Status:** active
**Who:** [Name of the person who made or approved it, or "agent, unreviewed"]
**Why:** [What drove the decision. Two sentences at most.]
**Rejected:** [What was considered and passed over, and why. Two sentences at most.]
**Check:** [What a violation would look like in this repo, or "none" for a process decision]
**Ref:** session [session id] @ [short commit hash when decided]

Status is `active` or `superseded`. The Status line is the only part of an existing entry that may ever be edited.

One other line is maintained rather than appended: a `<!-- last-audited: YYYY-MM-DD @ hash -->` marker directly under the `# Decisions` heading, written by the audit skill. -->

# Decisions
```

## Execution order

1. If the check above says `DECISIONS_EXISTS`, say so and stop
2. Create `decisions.md` from the template above
3. Report that it was created, and that new sessions will now show the log and record decisions as they are made
4. If `git rev-list --count HEAD` is 5 or more, offer the backfill once
