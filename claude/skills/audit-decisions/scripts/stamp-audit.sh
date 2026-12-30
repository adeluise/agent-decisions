#!/usr/bin/env bash
# Writes the last-audited marker on the line directly under the
# "# Decisions" heading of decisions.md, so the next audit knows which
# commits are new. Replaces an existing marker rather than adding a second
# one, changes no other line, and prints the line it wrote.
# Run from the project root. Needs only bash, awk, and git.

if [ ! -f decisions.md ]; then
  echo "decisions.md not found in $(pwd); run the scaffold-decisions skill to create it." >&2
  exit 1
fi

# Same fallback as the session-start hook when there is no commit to name.
head=$(git rev-parse --short HEAD 2>/dev/null)
[ -n "$head" ] || head="no-commit"
marker="<!-- last-audited: $(date +%Y-%m-%d) @ $head -->"

# Only a heading outside comment blocks counts.
has_heading=$(awk '
  /^<!-- last-audited:/ { next }
  /<!--/ { in_comment = 1 }
  in_comment { if (/-->/) in_comment = 0; next }
  /^# Decisions[[:space:]]*$/ { print "yes"; exit }
' decisions.md)
if [ "$has_heading" != "yes" ]; then
  echo "No '# Decisions' heading in decisions.md: not stamping. Add the heading back, then re-run." >&2
  exit 1
fi

tmp=$(mktemp "decisions.md.XXXXXX") || exit 1
trap 'rm -f "$tmp"' EXIT

# Drop every existing marker line, then print the new one right after the
# first heading. Comment tracking ignores marker lines, which open and close
# on the same line.
awk -v marker="$marker" '
  /^<!-- last-audited:/ { next }
  /<!--/ { in_comment = 1 }
  in_comment { if (/-->/) in_comment = 0; print; next }
  { print }
  !done && /^# Decisions[[:space:]]*$/ { print marker; done = 1 }
' decisions.md > "$tmp" || exit 1

# awk ends every line with a newline. If the original file did not end with
# one, take it back off so nothing else in the file changes.
if [ -n "$(tail -c 1 decisions.md)" ]; then
  printf '%s' "$(cat "$tmp")" > "$tmp.trim" && mv "$tmp.trim" "$tmp"
fi

# Copy over the original rather than moving, so its permissions are kept.
cat "$tmp" > decisions.md || exit 1
echo "$marker"
