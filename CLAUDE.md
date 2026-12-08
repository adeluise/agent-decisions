# agent-continuity

## Philosophy
Skills are curated. A skill earns its place by being useful across multiple projects over time. Don't create a skill for a one-off task or something a prompt can handle. Durability over cleverness.

## README
Concise and direct. One-liner table summarizing all skills, then a short paragraph per skill.
No feature lists, badges, or filler. When editing, make minimal targeted changes.

## Reference
Anthropic skill docs: https://code.claude.com/docs/en/skills.md

<!-- context-system -->
## Context system

`state.md` is injected automatically at session start by a SessionStart hook — orient from it before acting. Run the orient skill for a full structured orientation with staleness checks.

When a decision is made in conversation that closes a door or rejects an alternative, immediately append one line to `scratch.md`: what was decided, why, what was rejected. Do not ask, do not announce it. The preserve skill curates these later.

Files:
- `state.md` — context bridge between sessions (tracked)
- `decisions.md` — append-only decision log (tracked)
- `scratch.md` — ephemeral working notes and decision captures, harvested and wiped by the preserve skill (gitignored)
