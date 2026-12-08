#!/usr/bin/env bash
# continuity — black box recorder (SessionEnd).
# Appends a terse git summary of the session to scratch.md. Runs with cwd set to
# the project directory, so relative paths are correct. Must never block a
# session from ending: every failure path exits 0 and stays silent.

SCRATCH_HEADER='<!-- Ephemeral working notes: ideas, open questions, decision captures, and automatic session records. Gitignored. Harvested into state.md / decisions.md and wiped by the preserve skill. -->'

# Joins stdin lines into a single ", "-separated string.
join_lines() {
  awk 'NF { if (out == "") out = $0; else out = out ", " $0 } END { print out }'
}

record() {
  # Not a continuity project — no-op (plugin hooks run in every project).
  [ -f state.md ] && [ -f decisions.md ] || return 0
  git rev-parse --is-inside-work-tree >/dev/null 2>&1 || return 0

  branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null)
  head=$(git rev-parse --short HEAD 2>/dev/null)
  porcelain=$(git status --porcelain 2>/dev/null)

  # Skip-if-nothing: clean tree and the last recorded head is still HEAD.
  if [ -z "$porcelain" ] && [ -n "$head" ] && [ -f scratch.md ]; then
    last=$(grep -o '<!-- head: [^ ]* -->' scratch.md 2>/dev/null | tail -n 1 |
      sed 's/^<!-- head: //; s/ -->$//')
    [ "$last" = "$head" ] && return 0
  fi

  diffstat=$(git diff --shortstat HEAD 2>/dev/null | sed 's/^[[:space:]]*//')
  [ -n "$diffstat" ] || diffstat=$(git diff --shortstat 2>/dev/null | sed 's/^[[:space:]]*//')
  [ -n "$diffstat" ] || diffstat="(clean)"

  # Tracked changes only; renames collapse to the new path.
  changed=$(printf '%s\n' "$porcelain" | grep -v '^??' | sed 's/^...//; s/.* -> //' | join_lines)
  [ -n "$changed" ] || changed="(none)"

  untracked=$(git ls-files --others --exclude-standard 2>/dev/null | join_lines)
  [ -n "$untracked" ] || untracked="(none)"

  [ -n "$branch" ] || branch="(unknown)"

  if [ ! -f scratch.md ]; then
    printf '%s\n\n# Scratch\n' "$SCRATCH_HEADER" > scratch.md || return 0
  fi

  {
    printf '\n## Session record — %s\n' "$(date '+%Y-%m-%d %H:%M')"
    printf '<!-- head: %s -->\n' "$head"
    printf -- '- branch: %s\n' "$branch"
    printf -- '- diff: %s\n' "$diffstat"
    printf -- '- changed: %s\n' "$changed"
    printf -- '- untracked: %s\n' "$untracked"
  } >> scratch.md
}

record >/dev/null 2>&1
exit 0
