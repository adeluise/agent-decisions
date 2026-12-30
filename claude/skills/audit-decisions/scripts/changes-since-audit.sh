#!/usr/bin/env bash
# Lists the commits made since the last audit, with the files each changed,
# so the audit can look for decisions that never reached the log.
# The first line always says what range was used. With no usable
# last-audited marker it falls back to the most recent commits.
# Merge commits are left out: they repeat changes already listed.
# Run from the project root. Needs only bash, git, and sed.

# Enough to cover a typical stretch between audits without flooding the
# context; the audit only needs the decision-shaped commits out of these.
FALLBACK_COUNT=30

if [ ! -f decisions.md ]; then
  echo "decisions.md not found in $(pwd); run the scaffold-decisions skill to create it." >&2
  exit 1
fi

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "Not a git repository: no commit history to check."
  exit 0
fi

if ! git rev-parse -q --verify HEAD >/dev/null 2>&1; then
  echo "No commits yet: no history to check."
  exit 0
fi

# The marker is a whole line of its own. The header comment mentions the
# marker mid-sentence, so anchoring at the start of the line skips it.
marker=$(grep -m 1 '^<!-- last-audited:' decisions.md)
hash=$(printf '%s\n' "$marker" | sed -n 's/^<!-- last-audited:[[:space:]]*[0-9-]*[[:space:]]*@[[:space:]]*\([^[:space:]]*\)[[:space:]]*-->.*/\1/p')

range=""
if [ -z "$marker" ]; then
  echo "No last-audited marker in decisions.md: showing the last $FALLBACK_COUNT commits."
elif [ -z "$hash" ]; then
  echo "Could not read a commit hash from the marker ($marker): showing the last $FALLBACK_COUNT commits."
elif ! git rev-parse -q --verify "$hash^{commit}" >/dev/null 2>&1; then
  echo "Marker names commit $hash, which is not in this repository (rebased away, or a shallow clone): showing the last $FALLBACK_COUNT commits."
elif ! git merge-base --is-ancestor "$hash" HEAD 2>/dev/null; then
  echo "Marker names commit $hash, which is not in the history of HEAD: showing the last $FALLBACK_COUNT commits."
else
  echo "$marker"
  range="$hash..HEAD"
fi

if [ -n "$range" ]; then
  count=$(git rev-list --no-merges --count "$range")
  log_args="$range"
else
  count=$(git rev-list --no-merges --count -n "$FALLBACK_COUNT" HEAD)
  log_args="-n $FALLBACK_COUNT HEAD"
fi

if [ "$count" -eq 0 ]; then
  echo "No commits since the last audit."
  exit 0
fi

# log_args is deliberately unquoted: it is either one range or "-n N HEAD".
# shellcheck disable=SC2086
git log --no-merges --date=short --name-status --format='%n%h %ad %s' $log_args
echo
echo "$count commits listed."
