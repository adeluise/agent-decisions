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

### 2026-12-07 — The product is the why: one file, one hook, one audit command
**Status:** active
**Who:** Anthony DeLuise
**Why:** Code and git already remember what was built, and agents ship their own memory. The gap is why a choice was made and whether it still holds.
**Rejected:** The v0.1 design of `state.md`, `scratch.md`, and the orient and preserve skills. They were rituals that only worked when remembered, so the tool went unused.
**Check:** No `state.md` or `scratch.md` templates, and no orient, preserve, or session-recorder code under `claude/`.
**Ref:** session 0c2499db-07a3-4d02-b14c-f1a7fba3b406 @ 4a13e63

### 2026-12-07 — The repo is the source of truth; transcripts are only a pointer
**Status:** active
**Who:** Anthony DeLuise
**Why:** Transcripts are machine-local, per-agent, and get cleaned up, so they don't survive a clone, a teammate, or a different agent. Every entry must carry its full why on its own.
**Rejected:** Raw transcripts as the source of truth with thin entries pointing into them. It breaks the goal of working across agents and machines.
**Check:** No skill or hook requires a transcript file to exist in order to work.
**Ref:** session 0c2499db-07a3-4d02-b14c-f1a7fba3b406 @ 4a13e63

### 2026-12-07 — No dependencies; search is grep
**Status:** active
**Who:** Anthony DeLuise
**Why:** Zero install burden, and grep over plain files is good enough at this size.
**Rejected:** A full-text index or any database, an MCP server, a vector store.
**Check:** Hooks and skills use only bash, git, and standard shell tools. No package manifest in the repo.
**Ref:** session 0c2499db-07a3-4d02-b14c-f1a7fba3b406 @ 4a13e63

### 2026-12-07 — The log is markdown, not JSON
**Status:** active
**Who:** Anthony DeLuise
**Why:** It is read and edited by people, renders on GitHub, and appending is just adding lines. Strict field labels make it parseable enough for the audit.
**Rejected:** JSON. It costs more tokens, reads worse in a diff, and agents get array appends wrong.
**Check:** The log is `decisions.md`, and no code parses or writes a JSON decision log.
**Ref:** session 0c2499db-07a3-4d02-b14c-f1a7fba3b406 @ 4a13e63

### 2026-12-07 — The agent logs decisions as they are made, told to by the startup hook
**Status:** active
**Who:** Anthony DeLuise
**Why:** Capture at the moment of decision keeps the rejected alternative fresh and needs no end-of-session step. Delivering the rule from the hook keeps setup from editing the user's `CLAUDE.md` and makes the rule testable in the plugin eval sandbox, which does not load `CLAUDE.md`.
**Rejected:** End-of-session capture by a preserve skill. A logging instruction that scaffold writes into `CLAUDE.md`.
**Check:** `claude/hooks/session-start.sh` prints the logging rule, and the scaffold skill does not write to `CLAUDE.md`.
**Ref:** session 0c2499db-07a3-4d02-b14c-f1a7fba3b406 @ 4a13e63

### 2026-12-07 — Claude Code only for v0.2
**Status:** active
**Who:** Anthony DeLuise
**Why:** Shipping now matters more than breadth. The file format stays agent-neutral so other agents can be added without changing it.
**Rejected:** Supporting other agents and `AGENTS.md` in this version. Shared memory for teams and across projects, where the planned fix for merge conflicts is one file per decision.
**Check:** Nothing in the `decisions.md` entry format names Claude or a Claude-specific path.
**Ref:** session 0c2499db-07a3-4d02-b14c-f1a7fba3b406 @ 4a13e63

### 2026-12-08 — Rename the project to agent-decisions, keeping the repo
**Status:** active
**Who:** Anthony DeLuise
**Why:** "Continuity" described session memory, which the product no longer is. Renaming the existing repo keeps its history.
**Rejected:** A new repo. The names herding-agents (too broad, saved for something bigger) and decisioni (reads as a typo).
**Check:** Plugin and marketplace manifests are named `agent-decisions`.
**Ref:** session 0c2499db-07a3-4d02-b14c-f1a7fba3b406 @ 4a13e63
