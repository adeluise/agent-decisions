# agent-decisions

A decision log for work you do with agents. It records why each technical choice was made, and checks that the code still follows it.

Code tells you what was built, and git tells you when, but neither explicitly tells you why.

This matters more now that agents write all your code, only ask you for trade off questions or are empowered to make their own decisions without you in the loop.

agent-decisions is an ADR (architecture decision record) equivalent. It logs decisions that show up in the code, not ones that live only in a spec.

## What a decision looks like

Every entry lives in one file, `decisions.md`, in your repo:

```markdown
### 2026-02-18 — Use SQLite, not Postgres
**Status:** active
**Who:** Maya Okafor
**Why:** The service runs on one box. SQLite handles the write volume with nothing extra to operate.
**Rejected:** Postgres. Backups, connections and a second deploy target are too much weight for a single-node service.
**Check:** No Postgres driver in `package.json`.
**Ref:** a1b2c3d
```

Two lines do most of the work. `Rejected` is what stops someone trying the same idea again. `Check` says what must stay true in the repo for the decision to hold, which is what lets an audit test it. `Ref` is the commit the repo was at when the decision was made.

## Where it sits

- **A spec:** what you're building and why, decided before you start.
- **This:** the technical choices made while building, each with its reason and a way to check it.

The two go together. Check out [ProductSpec](https://github.com/gokulrajaram/ProductSpec) for creating specs for agents.

This isn't a memory system. It doesn't try to remember everything, only the reasons, in a file anyone can read.

This isn't a replacement for `CLAUDE.md` or `AGENTS.md`. Those files tell the agent how to work; this records why specific choices were made.

## How it works

| Piece | When | What it does |
|-------|------|--------------|
| `decisions.md` | Always | The log. Plain markdown, tracked in git, append-only |
| Startup hook | Every session | Shows the agent the active decisions and tells it to log new ones as they happen |
| `scaffold-decisions` | Once per project | Creates `decisions.md` |
| `audit-decisions` | When you want | Checks every decision against the code, and the code against the log |

There's nothing to remember to run. The hook fires when a session starts, and the agent writes each entry at the moment the decision is made, while the rejected alternative is still fresh.

## What counts as a decision

Most choices aren't worth logging. The test is whether undoing it would cost more than an hour, or whether someone could undo it by accident because the reason isn't visible in the code.

- **Logged:** a dependency chosen, a data model, an architecture choice, a subsystem removed, a rule adopted.
- **Not logged:** naming, formatting, bug fixes, anything trivial or quickly reversed.

`Who` is your name if you made or approved the choice. If an agent chose on its own, it signs with the product it runs in and the word `unreviewed`, as in `Claude Code, unreviewed`, and adds its model when it knows it. That way you can always tell which choices nobody has looked at.

## scaffold-decisions

Run it once per project. It creates `decisions.md` and nothing else, and it never overwrites a log that already exists. If the repo already has history, the first audit will find the decisions buried in its recent commits and offer to draft entries for them.

Invoke `/agent-decisions:scaffold-decisions`, or say "set up a decision log for this project."

## audit-decisions

A log nobody checks goes stale, and a stale log is worse than none, because people trust it. The audit checks in both directions.

- **Log against code.** Each active decision is tested against its Check and comes back **holding**, **violated** (the code contradicts a decision that should still stand), **superseded candidate** (the project moved on but the log doesn't say so), or **cannot verify**. Every finding cites a file or commit.
- **Code against log.** Commits since the last audit that look like decisions but have no entry are listed as **unlogged changes**.

It also lists the entries an agent logged that nobody has approved. It never fixes code and never rewords an entry. It writes two things only: a marker saying when the last audit ran, and a Status change if you confirm one. See [`example/audit-output.md`](example/audit-output.md) for a full run.

Invoke `/agent-decisions:audit-decisions`, or ask "do our past decisions still hold?"

## Install

In Claude Code:

```
/plugin marketplace add adeluise/agent-decisions
/plugin install agent-decisions@agent-decisions
```

To work on it from a clone:

```bash
claude --plugin-dir ./claude
```

There are no dependencies. The hook and the audit scripts use bash and git.

## Limits

- **Claude Code only, for now.** The log format and scripts are agent-neutral, and support for other agents is next.
- **Parallel branches can conflict.** The log is shared through git like any other file, so two branches that both append will conflict at the end of it. Keep both entries when you merge.

MIT licensed.
