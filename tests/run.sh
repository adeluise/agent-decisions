#!/usr/bin/env bash
# Plain-bash tests for the continuity plugin hooks. No dependencies beyond
# bash, git, coreutils (python3 or node used only for JSON validity).
# Run: bash tests/run.sh

REPO_ROOT=$(cd "$(dirname "$0")/.." && pwd)
HOOKS="$REPO_ROOT/claude/hooks"
RECORD="$HOOKS/record-session.sh"
NOTICE="$HOOKS/scratch-notice.sh"

TMPROOT=$(mktemp -d "${TMPDIR:-/tmp}/continuity-tests.XXXXXX") || exit 1
trap 'rm -rf "$TMPROOT"' EXIT

export GIT_AUTHOR_NAME="Continuity Tests"
export GIT_AUTHOR_EMAIL="tests@example.invalid"
export GIT_COMMITTER_NAME="$GIT_AUTHOR_NAME"
export GIT_COMMITTER_EMAIL="$GIT_AUTHOR_EMAIL"

CANONICAL_HEADER='<!-- Ephemeral working notes: ideas, open questions, decision captures, and automatic session records. Gitignored. Harvested into state.md / decisions.md and wiped by the preserve skill. -->'

PASS=0
FAIL=0
SKIP=0

pass() { PASS=$((PASS + 1)); printf 'PASS  %s\n' "$1"; }
fail() { FAIL=$((FAIL + 1)); printf 'FAIL  %s\n        %s\n' "$1" "$2"; }
skip() { SKIP=$((SKIP + 1)); printf 'SKIP  %s (%s)\n' "$1" "$2"; }

assert_true() { # name, status, detail
  if [ "$2" -eq 0 ]; then pass "$1"; else fail "$1" "$3"; fi
}

assert_eq() { # name, expected, actual
  if [ "$2" = "$3" ]; then pass "$1"; else fail "$1" "expected [$2] got [$3]"; fi
}

assert_contains() { # name, haystack, needle
  case "$2" in
    *"$3"*) pass "$1" ;;
    *) fail "$1" "expected to contain [$3] in: $(printf '%s' "$2" | head -c 400)" ;;
  esac
}

assert_not_contains() { # name, haystack, needle
  case "$2" in
    *"$3"*) fail "$1" "unexpectedly contains [$3]" ;;
    *) pass "$1" ;;
  esac
}

assert_match() { # name, string, ERE
  if printf '%s\n' "$2" | grep -Eq "$3"; then pass "$1"; else fail "$1" "no line matched /$3/ in: $(printf '%s' "$2" | head -c 400)"; fi
}

assert_empty() { # name, value
  if [ -z "$2" ]; then pass "$1"; else fail "$1" "expected empty, got: $(printf '%s' "$2" | head -c 400)"; fi
}

assert_nonempty() { # name, value
  if [ -n "$2" ]; then pass "$1"; else fail "$1" "expected non-empty output"; fi
}

# --- fixture helpers ---------------------------------------------------------

new_dir() { # name -> path
  d="$TMPROOT/$1"
  rm -rf "$d"
  mkdir -p "$d"
  printf '%s' "$d"
}

continuity_files() { # dir
  printf '# State\n' > "$1/state.md"
  printf '# Decisions\n' > "$1/decisions.md"
}

init_repo() { # dir  (git repo, main branch, one commit, scratch.md gitignored)
  git init -q "$1" >/dev/null 2>&1
  git -C "$1" symbolic-ref HEAD refs/heads/main >/dev/null 2>&1
  printf 'scratch.md\n' > "$1/.gitignore"
  printf 'hello\n' > "$1/app.txt"
  git -C "$1" add -A >/dev/null 2>&1
  git -C "$1" commit -qm "initial" >/dev/null 2>&1
}

snapshot() { # dir -> listing of everything but .git
  (cd "$1" && find . -path ./.git -prune -o -print 2>/dev/null | LC_ALL=C sort)
}

run_hook() { # script, dir  -> sets RC, OUT, ERR
  OUT=$(cd "$2" && bash "$1" 2>"$TMPROOT/stderr.txt")
  RC=$?
  ERR=$(cat "$TMPROOT/stderr.txt" 2>/dev/null)
}

json_valid() { # file -> 0 valid, 1 invalid, 2 no validator
  if command -v python3 >/dev/null 2>&1; then
    python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$1" >/dev/null 2>&1
  elif command -v node >/dev/null 2>&1; then
    node -e 'JSON.parse(require("fs").readFileSync(process.argv[1],"utf8"))' "$1" >/dev/null 2>&1
  else
    return 2
  fi
}

section() { printf '\n--- %s\n' "$1"; }

# --- 1. record-session: not a continuity project -----------------------------

section "record-session guards"

D=$(new_dir non-continuity)
init_repo "$D"
BEFORE=$(snapshot "$D")
run_hook "$RECORD" "$D"
AFTER=$(snapshot "$D")
assert_eq "record: non-continuity dir exits 0" "0" "$RC"
assert_eq "record: non-continuity dir changes nothing" "$BEFORE" "$AFTER"
assert_true "record: non-continuity dir creates no scratch.md" "$([ ! -f "$D/scratch.md" ]; echo $?)" "scratch.md was created"
assert_empty "record: non-continuity dir is silent on stderr" "$ERR"

# --- 2. record-session: continuity files but not a git repo ------------------

D=$(new_dir not-a-repo)
continuity_files "$D"
BEFORE=$(snapshot "$D")
run_hook "$RECORD" "$D"
AFTER=$(snapshot "$D")
assert_eq "record: non-git dir exits 0" "0" "$RC"
assert_eq "record: non-git dir changes nothing" "$BEFORE" "$AFTER"
assert_true "record: non-git dir creates no scratch.md" "$([ ! -f "$D/scratch.md" ]; echo $?)" "scratch.md was created"

# --- 3. record-session: dirty tree appends an entry ---------------------------

section "record-session entry format"

D=$(new_dir dirty-tree)
init_repo "$D"
continuity_files "$D"
git -C "$D" add -A >/dev/null 2>&1
git -C "$D" commit -qm "add continuity files" >/dev/null 2>&1
printf '%s\n\n# Scratch\n' "$CANONICAL_HEADER" > "$D/scratch.md"
printf 'hello\nchanged line\n' > "$D/app.txt"          # tracked modification
printf 'new\n' > "$D/newfile.txt"                       # untracked
HEAD_SHORT=$(git -C "$D" rev-parse --short HEAD)
run_hook "$RECORD" "$D"
BODY=$(cat "$D/scratch.md")
assert_eq "record: dirty tree exits 0" "0" "$RC"
assert_match "record: appends '## Session record — YYYY-MM-DD HH:MM'" "$BODY" '^## Session record — [0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}$'
assert_contains "record: writes head marker" "$BODY" "<!-- head: $HEAD_SHORT -->"
assert_match "record: writes branch line" "$BODY" '^- branch: main$'
assert_match "record: writes diff line" "$BODY" '^- diff: .+'
assert_not_contains "record: diff is not (clean) on a dirty tree" "$(printf '%s\n' "$BODY" | grep '^- diff:')" "(clean)"
assert_match "record: changed line lists modified tracked file" "$BODY" '^- changed: .*app\.txt'
assert_match "record: untracked line lists untracked file" "$BODY" '^- untracked: .*newfile\.txt'
assert_not_contains "record: untracked file not listed as changed" "$(printf '%s\n' "$BODY" | grep '^- changed:')" "newfile.txt"
assert_contains "record: preserves existing scratch content" "$BODY" "# Scratch"
assert_empty "record: silent on stdout" "$OUT"
assert_empty "record: silent on stderr" "$ERR"

# --- 4. record-session: creates scratch.md when missing -----------------------

D=$(new_dir no-scratch)
init_repo "$D"
continuity_files "$D"
printf 'edited\n' >> "$D/app.txt"
run_hook "$RECORD" "$D"
assert_eq "record: missing scratch.md exits 0" "0" "$RC"
assert_true "record: creates scratch.md" "$([ -f "$D/scratch.md" ]; echo $?)" "scratch.md not created"
FIRST=$(head -n 1 "$D/scratch.md" 2>/dev/null)
assert_eq "record: created scratch.md has canonical header" "$CANONICAL_HEADER" "$FIRST"
BODY=$(cat "$D/scratch.md" 2>/dev/null)
assert_match "record: created scratch.md has '# Scratch' heading" "$BODY" '^# Scratch$'
assert_match "record: created scratch.md gets the entry too" "$BODY" '^## Session record — '

# --- 5/6. skip-if-nothing dedup ----------------------------------------------

section "record-session skip-if-nothing"

D=$(new_dir dedup)
init_repo "$D"
continuity_files "$D"
git -C "$D" add -A >/dev/null 2>&1
git -C "$D" commit -qm "add continuity files" >/dev/null 2>&1
run_hook "$RECORD" "$D"                                  # clean tree, no marker yet -> writes
N1=$(grep -c '^## Session record' "$D/scratch.md" 2>/dev/null || echo 0)
assert_eq "record: first run on clean tree writes an entry" "1" "$N1"

run_hook "$RECORD" "$D"                                  # clean tree, marker == HEAD -> skip
N2=$(grep -c '^## Session record' "$D/scratch.md" 2>/dev/null || echo 0)
assert_eq "record: clean tree + matching head marker appends nothing" "1" "$N2"
assert_eq "record: skip path exits 0" "0" "$RC"

printf 'more\n' >> "$D/app.txt"
git -C "$D" commit -qam "second commit" >/dev/null 2>&1  # clean tree, new HEAD -> writes
NEW_HEAD=$(git -C "$D" rev-parse --short HEAD)
run_hook "$RECORD" "$D"
N3=$(grep -c '^## Session record' "$D/scratch.md" 2>/dev/null || echo 0)
assert_eq "record: clean tree + different head appends an entry" "2" "$N3"
assert_contains "record: new entry records the new head" "$(cat "$D/scratch.md")" "<!-- head: $NEW_HEAD -->"

# --- 7. record-session never fails -------------------------------------------

section "record-session never fails"

STUBS_ALL="$TMPROOT/stub-all"
mkdir -p "$STUBS_ALL"
printf '#!/bin/sh\nexit 1\n' > "$STUBS_ALL/git"
chmod +x "$STUBS_ALL/git"

STUBS_PART="$TMPROOT/stub-part"
mkdir -p "$STUBS_PART"
cat > "$STUBS_PART/git" <<'STUB'
#!/bin/sh
# succeeds only for the inside-work-tree probe; every other git call fails loudly
case "$*" in
  *"--is-inside-work-tree"*) echo true; exit 0 ;;
esac
echo "git: simulated failure" >&2
exit 1
STUB
chmod +x "$STUBS_PART/git"

D=$(new_dir git-broken)
init_repo "$D"
continuity_files "$D"
OUT=$(cd "$D" && PATH="$STUBS_ALL:$PATH" bash "$RECORD" 2>"$TMPROOT/stderr.txt"); RC=$?
ERR=$(cat "$TMPROOT/stderr.txt")
assert_eq "record: exits 0 when every git command fails" "0" "$RC"
assert_empty "record: silent when every git command fails" "$ERR"

OUT=$(cd "$D" && PATH="$STUBS_PART:$PATH" bash "$RECORD" 2>"$TMPROOT/stderr.txt"); RC=$?
ERR=$(cat "$TMPROOT/stderr.txt")
assert_eq "record: exits 0 when git fails after the guards" "0" "$RC"
assert_empty "record: swallows git stderr after the guards" "$ERR"

D=$(new_dir git-missing)
init_repo "$D"
continuity_files "$D"
EMPTYBIN="$TMPROOT/emptybin"
mkdir -p "$EMPTYBIN"
BASH_BIN=$(command -v bash)   # absolute path: bash itself must stay reachable
OUT=$(cd "$D" && PATH="$EMPTYBIN" "$BASH_BIN" "$RECORD" 2>"$TMPROOT/stderr.txt"); RC=$?
assert_eq "record: exits 0 when git is not on PATH" "0" "$RC"

# --- 8/9/10. scratch-notice ---------------------------------------------------

section "scratch-notice"

D=$(new_dir notice-template)
init_repo "$D"
continuity_files "$D"
printf '%s\n\n# Scratch\n\n' "$CANONICAL_HEADER" > "$D/scratch.md"
run_hook "$NOTICE" "$D"
assert_eq "notice: template-only scratch.md exits 0" "0" "$RC"
assert_empty "notice: template-only scratch.md prints nothing" "$OUT"
assert_empty "notice: template-only scratch.md is silent on stderr" "$ERR"

D=$(new_dir notice-old-template)
init_repo "$D"
continuity_files "$D"
printf '%s\n\n# Scratch\n' '<!-- Ephemeral working notes. Ideas, open questions, tangents during a session. Gitignored and wiped between sessions. -->' > "$D/scratch.md"
run_hook "$NOTICE" "$D"
assert_empty "notice: pre-0.2 template header is still template-only" "$OUT"

D=$(new_dir notice-no-scratch)
init_repo "$D"
continuity_files "$D"
run_hook "$NOTICE" "$D"
assert_eq "notice: missing scratch.md exits 0" "0" "$RC"
assert_empty "notice: missing scratch.md prints nothing" "$OUT"

D=$(new_dir notice-content)
init_repo "$D"
continuity_files "$D"
{
  printf '%s\n\n# Scratch\n\n' "$CANONICAL_HEADER"
  printf -- '- picked sqlite over postgres, rejected duckdb\n'
} > "$D/scratch.md"
run_hook "$NOTICE" "$D"
assert_eq "notice: non-empty scratch.md exits 0" "0" "$RC"
assert_nonempty "notice: non-empty scratch.md emits a notice" "$OUT"
assert_contains "notice: notice names scratch.md" "$OUT" "scratch.md"
assert_empty "notice: non-empty scratch.md is silent on stderr" "$ERR"

D=$(new_dir notice-session-record)
init_repo "$D"
continuity_files "$D"
{
  printf '%s\n\n# Scratch\n\n' "$CANONICAL_HEADER"
  printf '## Session record — 2026-08-11 09:30\n<!-- head: abc1234 -->\n- branch: main\n'
} > "$D/scratch.md"
run_hook "$NOTICE" "$D"
assert_nonempty "notice: session records alone trigger the notice" "$OUT"

D=$(new_dir notice-non-continuity)
init_repo "$D"
printf '%s\n\n# Scratch\n\nsome notes\n' "$CANONICAL_HEADER" > "$D/scratch.md"
run_hook "$NOTICE" "$D"
assert_eq "notice: non-continuity dir exits 0" "0" "$RC"
assert_empty "notice: non-continuity dir prints nothing" "$OUT"

D=$(new_dir notice-non-git)
continuity_files "$D"
printf '%s\n\n# Scratch\n\nsome notes\n' "$CANONICAL_HEADER" > "$D/scratch.md"
run_hook "$NOTICE" "$D"
assert_eq "notice: non-git dir exits 0" "0" "$RC"
assert_empty "notice: non-git dir prints nothing" "$OUT"

# --- 11. JSON validity --------------------------------------------------------

section "manifests"

for f in "$REPO_ROOT/claude/hooks/hooks.json" "$REPO_ROOT/claude/.claude-plugin/plugin.json"; do
  name="json: $(basename "$(dirname "$f")")/$(basename "$f") is valid JSON"
  if [ ! -f "$f" ]; then
    fail "$name" "file does not exist: $f"
    continue
  fi
  json_valid "$f"
  case $? in
    0) pass "$name" ;;
    1) fail "$name" "does not parse as JSON" ;;
    2) skip "$name" "no python3 or node available" ;;
  esac
done

if [ -f "$HOOKS/hooks.json" ] && command -v python3 >/dev/null 2>&1; then
  SHAPE=$(python3 - "$HOOKS/hooks.json" <<'PY' 2>/dev/null
import json, sys
d = json.load(open(sys.argv[1]))
h = d.get("hooks", {})
print("SessionEnd" in h and "SessionStart" in h)
PY
)
  assert_eq "json: hooks.json declares SessionEnd and SessionStart" "True" "$SHAPE"
else
  skip "json: hooks.json declares SessionEnd and SessionStart" "file missing or no python3"
fi

# --- 12. scripts exist, are executable, and parse -----------------------------

section "hook scripts"

for s in "$RECORD" "$NOTICE"; do
  b=$(basename "$s")
  assert_true "script: $b exists" "$([ -f "$s" ]; echo $?)" "missing $s"
  assert_true "script: $b is executable" "$([ -x "$s" ]; echo $?)" "exec bit not set on $s"
  if [ -f "$s" ]; then
    bash -n "$s" 2>"$TMPROOT/stderr.txt"
    assert_true "script: $b passes bash -n" "$?" "$(cat "$TMPROOT/stderr.txt")"
  else
    fail "script: $b passes bash -n" "file missing"
  fi
done

# --- summary ------------------------------------------------------------------

printf '\n=====================================\n'
printf 'passed: %s  failed: %s  skipped: %s\n' "$PASS" "$FAIL" "$SKIP"
if [ "$FAIL" -gt 0 ]; then
  printf 'RESULT: FAIL\n'
  exit 1
fi
printf 'RESULT: PASS\n'
exit 0
