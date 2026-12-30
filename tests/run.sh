#!/usr/bin/env bash
# Plain-bash tests for the agent-decisions session-start hook and audit scripts.
# Needs only bash and git. Run: bash tests/run.sh

REPO_ROOT=$(cd "$(dirname "$0")/.." && pwd)
HOOK="$REPO_ROOT/claude/hooks/session-start.sh"

TMPROOT=$(mktemp -d "${TMPDIR:-/tmp}/agent-decisions-tests.XXXXXX") || exit 1
trap 'rm -rf "$TMPROOT"' EXIT

export GIT_AUTHOR_NAME="Test User" GIT_AUTHOR_EMAIL="tests@example.invalid"
export GIT_COMMITTER_NAME="$GIT_AUTHOR_NAME" GIT_COMMITTER_EMAIL="$GIT_AUTHOR_EMAIL"
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null

PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); printf 'PASS  %s\n' "$1"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL  %s\n        %s\n' "$1" "$2"; }
has() { case "$2" in *"$3"*) pass "$1" ;; *) fail "$1" "missing [$3]" ;; esac; }
lacks() { case "$2" in *"$3"*) fail "$1" "unexpected [$3]" ;; *) pass "$1" ;; esac; }
eq() { if [ "$2" = "$3" ]; then pass "$1"; else fail "$1" "expected [$2] got [$3]"; fi; }

INPUT='{"session_id":"abc-123","transcript_path":"/tmp/x.jsonl","hook_event_name":"SessionStart","source":"startup"}'

run() { # dir, stdin -> OUT, ERR, RC
  OUT=$(cd "$1" && printf '%s' "$2" | bash "$HOOK" 2>"$TMPROOT/err")
  RC=$?
  ERR=$(cat "$TMPROOT/err")
}

repo() { # name -> path of a git repo with one commit
  d="$TMPROOT/$1"
  mkdir -p "$d"
  git init -q "$d"
  git -C "$d" config user.name "Test User"
  printf 'hello\n' > "$d/app.txt"
  git -C "$d" add -A
  git -C "$d" commit -qm "Initial commit"
  printf '%s' "$d"
}

log() { # dir: header comment with a template heading, two active entries, one superseded
  cat > "$1/decisions.md" <<'EOF'
<!-- Append-only log.

### YYYY-MM-DD — [The decision, as a short statement]
**Status:** active
-->

# Decisions

### 2026-01-05 — Use SQLite, not Postgres
**Status:** active
**Why:** One box.

### 2026-02-01 — Store payloads inline
**Status:** superseded
**Why:** One write path.

### 2026-03-09 — Hand-written SQL, no ORM
**Why:** Twelve queries.
EOF
}

# No decisions.md: silent no-op.
D=$(repo none)
run "$D" "$INPUT"
eq "no log: exits 0" "0" "$RC"
eq "no log: prints nothing" "" "$OUT"

# Normal project.
D=$(repo normal)
log "$D"
HEAD_SHORT=$(git -C "$D" rev-parse --short HEAD)
run "$D" "$INPUT"
eq "log: exits 0" "0" "$RC"
eq "log: silent on stderr" "" "$ERR"
has "log: lists an active entry" "$OUT" "- 2026-01-05 — Use SQLite, not Postgres"
has "log: entry with no Status line is active" "$OUT" "- 2026-03-09 — Hand-written SQL, no ORM"
lacks "log: hides superseded entry" "$OUT" "Store payloads inline"
lacks "log: skips the template heading in the header comment" "$OUT" "YYYY-MM-DD"
lacks "log: does not list commits" "$OUT" "Recent commits"
lacks "log: does not print commit subjects" "$OUT" "Initial commit"
has "log: prints the logging rule" "$OUT" "Logging rule:"
eq "log: Ref is only the short hash" "- Ref: $HEAD_SHORT" "$(printf '%s\n' "$OUT" | grep '^- Ref:')"
has "log: Who carries the git user name" "$OUT" '"Test User"'

# Empty log.
D=$(repo empty)
printf '<!-- header -->\n\n# Decisions\n' > "$D/decisions.md"
run "$D" "$INPUT"
has "empty log: says none logged" "$OUT" "No active decisions logged yet."
has "empty log: still prints the rule" "$OUT" "Logging rule:"

# The hook ignores stdin: empty or garbage input gives the same output.
D=$(repo stdin)
log "$D"
run "$D" "$INPUT"
WANT=$OUT
for input in "" "not json"; do
  run "$D" "$input"
  eq "stdin [$input]: exits 0" "0" "$RC"
  eq "stdin [$input]: output is unchanged" "$WANT" "$OUT"
done

D="$TMPROOT/nogit"
mkdir -p "$D"
log "$D"
run "$D" "$INPUT"
eq "no git: exits 0" "0" "$RC"
eq "no git: silent on stderr" "" "$ERR"
has "no git: still lists decisions" "$OUT" "Use SQLite, not Postgres"
has "no git: Ref falls back" "$OUT" "- Ref: no-commit"

# ---------------------------------------------------------------------------
# audit-decisions scripts
SCRIPTS="$REPO_ROOT/claude/skills/audit-decisions/scripts"

script() { # dir, script name -> OUT, ERR, RC
  OUT=$(cd "$1" && bash "$SCRIPTS/$2" 2>"$TMPROOT/err")
  RC=$?
  ERR=$(cat "$TMPROOT/err")
}

commit() { # dir, subject: one new commit touching a file named after the subject
  printf '%s\n' "$2" > "$1/$(printf '%s' "$2" | tr ' ' '_').txt"
  git -C "$1" add -A
  git -C "$1" commit -qm "$2"
}

# Missing log: all three scripts fail with a one-line message on stderr.
D=$(repo scripts-none)
for s in list-decisions.sh changes-since-audit.sh stamp-audit.sh; do
  script "$D" "$s"
  eq "$s, no log: exits non-zero" "1" "$RC"
  has "$s, no log: says what to run" "$ERR" "scaffold-decisions"
  eq "$s, no log: one line on stderr" "1" "$(printf '%s\n' "$ERR" | wc -l | tr -d ' ')"
done
[ ! -f "$D/decisions.md" ] && pass "stamp-audit.sh, no log: creates nothing" ||
  fail "stamp-audit.sh, no log: creates nothing" "decisions.md was created"

# list-decisions.sh
D=$(repo list)
cat > "$D/decisions.md" <<'EOF'
<!-- Append-only log.

### YYYY-MM-DD — [The decision, as a short statement]
**Status:** active
**Who:** [Name]
-->

# Decisions
<!-- last-audited: 2026-04-01 @ abc1234 -->

### 2026-01-05 — Use SQLite, not Postgres
**Status:** active
**Who:** Dana Ruiz
**Why:** One box.
**Check:** `pg` appears in package.json.
**Ref:** aaa1111

### 2026-02-01 — Store payloads inline
**Status:** superseded
**Who:** Dana Ruiz
**Why:** One write path.

### 2026-03-09 — Hand-written SQL, no ORM
**Why:** Twelve queries.
EOF
script "$D" list-decisions.sh
eq "list: exits 0" "0" "$RC"
has "list: shows an active heading" "$OUT" "2026-01-05 — Use SQLite, not Postgres"
has "list: shows Who" "$OUT" "  Who: Dana Ruiz"
has "list: shows Check" "$OUT" '  Check: `pg` appears in package.json.'
has "list: shows Ref" "$OUT" "  Ref: aaa1111"
has "list: entry with no Status line is active" "$OUT" "2026-03-09 — Hand-written SQL, no ORM"
has "list: missing Who prints (none)" "$OUT" "Hand-written SQL, no ORM
  Who: (none)
  Check: (none)
  Ref: (none)"
lacks "list: skips the header-comment template" "$OUT" "YYYY-MM-DD"
lacks "list: skips superseded entries" "$OUT" "Store payloads inline"
eq "list: last line counts active and superseded" "2 active, 1 superseded" "$(printf '%s\n' "$OUT" | tail -n 1)"

# changes-since-audit.sh
D=$(repo changes)
commit "$D" "Add retry queue"
OLD=$(git -C "$D" rev-parse --short HEAD)
commit "$D" "Swap axios for fetch"
commit "$D" "Delete polling job"
printf '<!-- header -->\n\n# Decisions\n' > "$D/decisions.md"

script "$D" changes-since-audit.sh
eq "changes, no marker: exits 0" "0" "$RC"
has "changes, no marker: says so on the first line" "$(printf '%s\n' "$OUT" | head -n 1)" "No last-audited marker"
has "changes, no marker: falls back to recent commits" "$OUT" "Initial commit"
has "changes, no marker: lists changed files" "$OUT" "Delete_polling_job.txt"

printf '<!-- header -->\n\n# Decisions\n<!-- last-audited: 2026-04-01 @ %s -->\n' "$OLD" > "$D/decisions.md"
script "$D" changes-since-audit.sh
eq "changes, valid marker: exits 0" "0" "$RC"
eq "changes, valid marker: first line is the marker" "<!-- last-audited: 2026-04-01 @ $OLD -->" "$(printf '%s\n' "$OUT" | head -n 1)"
has "changes, valid marker: lists a later commit" "$OUT" "Swap axios for fetch"
has "changes, valid marker: lists the newest commit" "$OUT" "Delete polling job"
lacks "changes, valid marker: omits the audited commit" "$OUT" "Add retry queue"
lacks "changes, valid marker: omits older commits" "$OUT" "Initial commit"
has "changes, valid marker: counts commits" "$OUT" "2 commits listed."

git -C "$D" checkout -q -b side HEAD~1
commit "$D" "Side work"
git -C "$D" checkout -q -
git -C "$D" merge -q --no-ff -m "Merge side branch" side
script "$D" changes-since-audit.sh
lacks "changes: excludes merge commits" "$OUT" "Merge side branch"
has "changes: includes commits from a merged branch" "$OUT" "Side work"

printf '<!-- header -->\n\n# Decisions\n<!-- last-audited: 2026-04-01 @ deadbee -->\n' > "$D/decisions.md"
script "$D" changes-since-audit.sh
eq "changes, unknown hash: exits 0" "0" "$RC"
eq "changes, unknown hash: silent on stderr" "" "$ERR"
has "changes, unknown hash: says so on the first line" "$(printf '%s\n' "$OUT" | head -n 1)" "deadbee, which is not in this repository"
has "changes, unknown hash: falls back to recent commits" "$OUT" "Initial commit"

D=$(repo changes-current)
printf '<!-- header -->\n\n# Decisions\n<!-- last-audited: 2026-04-01 @ %s -->\n' "$(git -C "$D" rev-parse --short HEAD)" > "$D/decisions.md"
script "$D" changes-since-audit.sh
has "changes, nothing new: says so" "$OUT" "No commits since the last audit."

D="$TMPROOT/changes-nogit"
mkdir -p "$D"
printf '# Decisions\n' > "$D/decisions.md"
script "$D" changes-since-audit.sh
eq "changes, no git: exits 0" "0" "$RC"
has "changes, no git: says so" "$OUT" "Not a git repository"

# stamp-audit.sh
D=$(repo stamp)
log "$D"
cp "$D/decisions.md" "$TMPROOT/stamp-before.md"
HEAD_SHORT=$(git -C "$D" rev-parse --short HEAD)
TODAY=$(date +%Y-%m-%d)
WANT="<!-- last-audited: $TODAY @ $HEAD_SHORT -->"
script "$D" stamp-audit.sh
eq "stamp: exits 0" "0" "$RC"
eq "stamp: prints the line it wrote" "$WANT" "$OUT"
eq "stamp: inserts directly under the heading" "$WANT" "$(grep -A 1 '^# Decisions$' "$D/decisions.md" | tail -n 1)"
if grep -v '^<!-- last-audited:' "$D/decisions.md" | cmp -s - "$TMPROOT/stamp-before.md"; then
  pass "stamp: insert changes nothing else"
else
  fail "stamp: insert changes nothing else" "other lines differ"
fi

printf '<!-- last-audited: 2025-01-01 @ 0000000 -->\n' > "$TMPROOT/old-marker"
awk -v m="$(cat "$TMPROOT/old-marker")" '{ print } /^# Decisions$/ { print m }' \
  "$TMPROOT/stamp-before.md" > "$D/decisions.md"
script "$D" stamp-audit.sh
eq "stamp: update exits 0" "0" "$RC"
eq "stamp: update leaves exactly one marker" "1" "$(grep -c '^<!-- last-audited:' "$D/decisions.md")"
eq "stamp: updates in place" "$WANT" "$(grep -A 1 '^# Decisions$' "$D/decisions.md" | tail -n 1)"
lacks "stamp: old marker is gone" "$(cat "$D/decisions.md")" "2025-01-01"
if grep -v '^<!-- last-audited:' "$D/decisions.md" | cmp -s - "$TMPROOT/stamp-before.md"; then
  pass "stamp: update changes nothing else"
else
  fail "stamp: update changes nothing else" "other lines differ"
fi
script "$D" stamp-audit.sh
eq "stamp: running twice still leaves one marker" "1" "$(grep -c '^<!-- last-audited:' "$D/decisions.md")"

printf '<!-- header -->\n\n# Decisions\n\n### 2026-01-05 — No trailing newline' > "$D/decisions.md"
script "$D" stamp-audit.sh
eq "stamp: keeps a missing trailing newline missing" "e" "$(tail -c 1 "$D/decisions.md")"

printf '<!-- header -->\n\n# Log\n\n### 2026-01-05 — Something\n' > "$D/decisions.md"
cp "$D/decisions.md" "$TMPROOT/noheading-before.md"
script "$D" stamp-audit.sh
eq "stamp, no heading: exits non-zero" "1" "$RC"
has "stamp, no heading: says why" "$ERR" "No '# Decisions' heading"
if cmp -s "$D/decisions.md" "$TMPROOT/noheading-before.md"; then
  pass "stamp, no heading: leaves the file alone"
else
  fail "stamp, no heading: leaves the file alone" "file changed"
fi

D="$TMPROOT/stamp-nogit"
mkdir -p "$D"
log "$D"
script "$D" stamp-audit.sh
eq "stamp, no git: exits 0" "0" "$RC"
has "stamp, no git: hash falls back" "$OUT" "@ no-commit -->"

# Skill files stay portable: no Claude-Code-only inline command lines.
for f in "$REPO_ROOT"/claude/skills/*/SKILL.md; do
  name=$(basename "$(dirname "$f")")
  if grep -q '^!`' "$f" || grep -q '!`' "$f"; then
    fail "skill $name: no inline ! commands" "found !\` in $f"
  else
    pass "skill $name: no inline ! commands"
  fi
  eq "skill $name: name matches folder" "name: $name" "$(grep -m 1 '^name:' "$f")"
done
for s in "$SCRIPTS"/*.sh; do
  [ -x "$s" ] && pass "script $(basename "$s") is executable" ||
    fail "script $(basename "$s") is executable" "not executable"
done

# The entry format is written out in three places; they must not drift apart.
header() { awk '/^<!-- Append-only log/ { on = 1 } on { print } on && /-->$/ { exit }' "$1"; }
TEMPLATE=$(header "$REPO_ROOT/claude/skills/scaffold-decisions/SKILL.md")
has "template: Ref is only the commit hash" "$TEMPLATE" "
**Ref:** [short commit hash when decided]
"
eq "template: decisions.md header matches" "$TEMPLATE" "$(header "$REPO_ROOT/decisions.md")"
eq "template: example header matches" "$TEMPLATE" "$(header "$REPO_ROOT/example/decisions.md")"

# Manifests parse (only if python3 is around; it is not required).
if command -v python3 >/dev/null 2>&1; then
  for f in claude/hooks/hooks.json claude/.claude-plugin/plugin.json .claude-plugin/marketplace.json; do
    if python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$REPO_ROOT/$f" 2>/dev/null; then
      pass "json: $f parses"
    else
      fail "json: $f parses" "invalid JSON"
    fi
  done
fi

printf '\npassed: %s  failed: %s\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
