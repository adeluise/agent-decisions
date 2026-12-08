#!/usr/bin/env bash
# agent-decisions — SessionStart hook.
# stdout is added to the agent's context. Prints the active decisions, recent
# git history, and the rule for logging new decisions. Silent in projects with
# no decisions.md. Must never block a session: every path exits 0.

main() {
  [ -f decisions.md ] || return 0

  # Hook input is JSON on stdin; pull session_id without needing jq.
  input=$(cat 2>/dev/null)
  session=$(printf '%s' "$input" |
    sed -n 's/.*"session_id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)
  [ -n "$session" ] || session="unknown"

  head=$(git rev-parse --short HEAD 2>/dev/null)
  [ -n "$head" ] || head="no-commit"
  who=$(git config user.name 2>/dev/null)
  [ -n "$who" ] || who="the user"

  # Headings of active entries. Skips the template inside the header comment
  # and any entry whose Status line says superseded.
  active=$(awk '
    /<!--/ { in_comment = 1 }
    in_comment { if (/-->/) in_comment = 0; next }
    /^### / { if (heading != "" && !superseded) print "- " heading
              heading = substr($0, 5); superseded = 0; next }
    /^\*\*Status:\*\*[[:space:]]*superseded/ { superseded = 1 }
    END { if (heading != "" && !superseded) print "- " heading }
  ' decisions.md 2>/dev/null)

  echo "This project keeps a decision log in decisions.md: why each big choice was made, what was rejected, and how to check it still holds."
  echo
  if [ -n "$active" ]; then
    echo "Active decisions (read the full entry in decisions.md before changing anything one covers):"
    printf '%s\n' "$active"
  else
    echo "No active decisions logged yet."
  fi

  recent=$(git log --oneline -5 2>/dev/null)
  if [ -n "$recent" ]; then
    echo
    echo "Recent commits:"
    printf '%s\n' "$recent"
  fi

  cat <<EOF

Logging rule: when a decision is made in this session, append an entry to decisions.md right away. Do not ask and do not announce it.
- A decision is a choice with a rejected alternative that would cost more than an hour to undo, or that someone could undo by mistake because the reason is not visible in the code: a dependency chosen, a data model, an architecture choice, a subsystem removed, a rule adopted.
- Do not log naming, formatting, bug fixes, or anything trivial or quickly reversed.
- Use the entry format in the comment at the top of decisions.md. Keep Why and Rejected to two sentences each.
- Who: "$who" if the user made or approved the choice; "agent, unreviewed" if you chose without them.
- Check: what a violation would look like in this repo, or "none" for a process decision.
- Ref: session $session @ $head
- Never edit an existing entry, except to change its Status to superseded when a new decision directly reverses it.
EOF
}

main 2>/dev/null
exit 0
