---
name: scaffold-decisions
description: "Sets up a decision log (decisions.md) in a project: a record of why each big choice was made, what was rejected, and how to check it still holds. Use this whenever the user wants to start tracking decisions, asks for a decision log, decisions.md, or ADRs, wants the agent to record why things were built the way they were, or complains about repeating themselves or losing the reasons behind past choices, even if they do not ask for a \"log\" by name. Also use it when audit-decisions reports that decisions.md is missing."
allowed-tools: Read, Write, Bash(test:*)
---

# Scaffold decisions

Create `decisions.md` in the project root. That one file is the whole setup: the session-start hook finds it and tells the agent to log decisions as they are made, and the audit-decisions skill checks it against the code.

## Steps

1. **Check for an existing log.** Run `test -f decisions.md` from the project root (or read it). If the file exists, leave it untouched, tell the user the log is already set up, and stop. A decision log is append-only history, so overwriting it would destroy exactly what it exists to keep.
2. **Create `decisions.md`** with the template below, exactly as written. Do not ask first: creating one empty log is safe and is what the user invoked this for.
3. **Report** that the log was created, and that new sessions will show it and record decisions as they happen. If the repo already has history, add that running audit-decisions will list past commits that look like unlogged decisions and offer to draft entries.

Create nothing else. No other files, and no edits to `CLAUDE.md`, `AGENTS.md`, `.gitignore`, or settings: the logging rule is delivered by the hook, so the user's own files never need changing.

## Template

```markdown
<!-- Append-only log of decisions: why each big choice was made, what was rejected, and how to check it still holds.

Entry format:

### YYYY-MM-DD — [The decision, as a short statement]
**Status:** active
**Who:** [Name of the person who made or approved it, or the agent's product name followed by "unreviewed", such as "Claude Code, unreviewed"; add the model in parentheses only if the agent knows it]
**Why:** [What drove the decision. Two sentences at most.]
**Rejected:** [What was considered and passed over, and why. Two sentences at most.]
**Check:** [What must stay true in this repo for the decision to hold, or "none" for a process decision]
**Ref:** [short commit hash when decided]

Status is `active` or `superseded`. The Status line is the only part of an existing entry that may ever be edited.

One other line is maintained rather than appended: a `<!-- last-audited: YYYY-MM-DD @ hash -->` marker directly under the `# Decisions` heading, written by the audit-decisions skill. -->

# Decisions
```
