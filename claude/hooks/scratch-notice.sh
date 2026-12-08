#!/usr/bin/env bash
# continuity — unharvested scratch notice (SessionStart).
# stdout is injected as context, so print only when scratch.md holds real
# content beyond the template. Never fails, never blocks a session start.

notice() {
  # Not a continuity project — no-op (plugin hooks run in every project).
  [ -f state.md ] && [ -f decisions.md ] || return 0
  git rev-parse --is-inside-work-tree >/dev/null 2>&1 || return 0
  [ -f scratch.md ] || return 0

  # Everything that is not a blank line, a whole-line HTML comment, or the heading.
  content=$(grep -v -E -e '^[[:space:]]*$' \
    -e '^[[:space:]]*<!--.*-->[[:space:]]*$' \
    -e '^[[:space:]]*#[[:space:]]*Scratch[[:space:]]*$' scratch.md 2>/dev/null)
  [ -n "$content" ] || return 0

  echo "scratch.md has unharvested content from previous sessions (working notes and/or session records). state.md may not reflect that work. Read scratch.md before acting; consider offering to run the preserve skill or folding it into orientation."
}

notice 2>/dev/null
exit 0
