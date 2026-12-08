# continuity

Coding agents forget between sessions. Losing your place is annoying. Losing *why* you chose something and what was rejected is expensive.

Continuity keeps both in the repo: three markdown files, four skills that maintain them.

| File | Purpose |
|------|---------|
| `decisions.md` | Append-only log of major decisions: what, when, why, what was rejected (tracked) |
| `state.md` | Context bridge between sessions, fully replaced at the end of each one (tracked) |
| `scratch.md` | Working notes and automatic session records — harvested and wiped by `preserve` (gitignored) |

`decisions.md` is the durable half. Decision logs are an old idea that failed in practice — not because writing them was hard, but because nothing ever read them. Here something does: the log loads into every session, and `audit` checks each entry against the code that shipped.

Plain markdown, versioned with the code. It survives a fresh clone, a new machine, a teammate — and any tool can read it, not just Claude Code.

Fastest way to understand it: [`example/`](example/) — a fictional webhook service with a filled-in `state.md`, eight months of decisions, and an audit run catching drift.

## What this is not

- **Not `claude --resume`.** That replays a raw transcript: machine-local, token-heavy, noisy. Continuity distills sessions into curated files versioned with the code.
- **Not a PRD or design doc.** Those capture intent up front and drift from the day they're merged. `state.md` is now-state; `decisions.md` is rationale as it accumulates.
- **Not CLAUDE.md.** CLAUDE.md is what's always true. Session state is what's true right now. Mixing them bloats every prompt with things that were true last Tuesday.
- **Not memory machinery.** No MCP server, no vector store, no embeddings, no schema. Rejections, not omissions: state stays legible — markdown in git, correctable in a text editor, zero runtime dependencies.

## Skills

| Skill | When | What it does |
|-------|------|--------------|
| `scaffold` | Once per project | Creates the three files, updates `.gitignore` and `CLAUDE.md`, installs the session-start hook |
| `orient` | Start of a session | Reads the files and recent git, presents where you are, flags staleness |
| `preserve` | End of a session, before `/clear` | Rewrites `state.md`, appends decisions, harvests and wipes `scratch.md`, offers one commit |
| `audit` | When the decision log feels stale | Checks each active decision against the code and git history, reports drift |

## Install

In Claude Code:

```
/plugin marketplace add adeluise/continuity
/plugin install continuity@continuity
```

Plugin skills are namespaced — `/continuity:scaffold`, `/continuity:orient`, and so on. This README uses the short names.

To hack on the skills without installing, run from a clone:

```bash
claude --plugin-dir ./claude
```

## scaffold

Run once per project. Creates whichever of the three files are missing (never overwrites), adds `scratch.md` to `.gitignore`, and appends a context-system block to `CLAUDE.md` — creating a minimal one if the project has none. It also installs a SessionStart hook that injects `state.md` on startup and after `/clear`, so every session starts oriented without invoking anything. The block tells Claude to jot decisions into `scratch.md` the moment they're made, while the rejected alternatives are still fresh.

Scaffold asks nothing, with one exception at the end: if it just created `decisions.md` and the repo has at least five commits, it offers once to backfill the log from git history — at most ten entries, each dated by its commit and citing it, written only if you approve.

Invoke `/continuity:scaffold`, or naturally: "Set up the context system for this project."

## orient

The deliberate version of the session-start hook: reads the three files and recent git, then presents a summary with the next step first. The staleness check lists commits made since `state.md` was last committed — and if `state.md` itself is uncommitted, it says the check is unreliable rather than guessing. A non-empty `scratch.md` is its own signal: only preserve wipes it, so anything left there is unharvested work from a session that skipped preserve. If the decision log has never been audited, or thirty commits have passed since it was, orient adds one line suggesting a pass. Read-only — it ends by waiting for direction, never by starting work.

Invoke `/continuity:orient`, or naturally: "Let's pick this back up."

## preserve

Run before `/clear`. Rewrites `state.md` in full: where you ended, what's working, what's broken, landmines, what to do first next session. Appends to `decisions.md` only what clears a threshold — a door closed, something explicitly rejected, rationale that won't be obvious later. New entries carry `**Status:** active`. The log is append-only with one exception: a decision that directly reverses an earlier entry flips that entry's Status to `superseded` — that line, nothing else.

Before wiping `scratch.md`, preserve harvests it: open questions, gotchas, and unfinished threads move into the matching `state.md` sections, and every note it discards is listed so nothing disappears silently. It also picks up the session records described below — how work from unpreserved sessions still reaches `state.md`. Then it asks its one question: commit `state.md` and `decisions.md`? Yes or no — committing stays your call.

Invoke `/continuity:preserve`, or naturally: "Let's wrap up."

## audit

Checks every active decision against the code and git history — superseded entries are skipped as history. Four buckets: **holding**, **violated** (the code contradicts a decision that should still stand — the drift is the bug), **superseded candidate** (the project moved past the decision, but nothing recorded it), and **cannot verify** (the evidence isn't in this repo — absence of evidence is never treated as violation). Every claim cites a file, symbol, or commit.

Read-only, with two exceptions: after you confirm, it flips a superseded candidate's Status line — nothing else in the file — and it stamps a `<!-- last-audited -->` marker under the `# Decisions` heading, which is what orient reads to know when the log is due. See [`example/audit-output.md`](example/audit-output.md) for a full run.

Invoke `/continuity:audit`, or naturally: "Do our past decisions still hold?"

## The session recorder

`preserve` only runs when you remember it. For the sessions you don't, the plugin ships a SessionEnd hook: when a session ends in a scaffolded project, it appends a few lines to `scratch.md` — branch, diff stat, changed and untracked files. That's the whole payload, written to a gitignored local file. Nothing leaves your machine. If the tree is clean and nothing moved since the last record, it writes nothing.

The point is recoverability. A session that ended without preserving used to leave no trace; now the next preserve harvests its records into `state.md`, and a SessionStart notice tells the next session that `scratch.md` holds unharvested work. In projects never scaffolded, both hooks exit without writing anything.

## Caveats

`state.md` is tracked so its history is versioned, but the system assumes a single user: preserve fully replaces the file, so two people preserving on one branch will conflict. Will solve it when there's a need.

MIT licensed.
