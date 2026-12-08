#!/usr/bin/env bash
# Plain-bash tests for the agent-decisions session-start hook.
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
has "log: shows recent commits" "$OUT" "Initial commit"
has "log: prints the logging rule" "$OUT" "Logging rule:"
has "log: Ref carries session id and head" "$OUT" "Ref: session abc-123 @ $HEAD_SHORT"
has "log: Who carries the git user name" "$OUT" '"Test User"'

# Empty log.
D=$(repo empty)
printf '<!-- header -->\n\n# Decisions\n' > "$D/decisions.md"
run "$D" "$INPUT"
has "empty log: says none logged" "$OUT" "No active decisions logged yet."
has "empty log: still prints the rule" "$OUT" "Logging rule:"

# Bad or missing stdin, and no git repo.
D=$(repo badinput)
log "$D"
run "$D" "not json"
eq "bad stdin: exits 0" "0" "$RC"
has "bad stdin: session falls back to unknown" "$OUT" "Ref: session unknown @"

D="$TMPROOT/nogit"
mkdir -p "$D"
log "$D"
run "$D" "$INPUT"
eq "no git: exits 0" "0" "$RC"
eq "no git: silent on stderr" "" "$ERR"
has "no git: still lists decisions" "$OUT" "Use SQLite, not Postgres"
has "no git: head falls back" "$OUT" "@ no-commit"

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
