#!/usr/bin/env bash
# Lists the active entries in decisions.md: heading, Who, Check, Ref.
# A missing field prints as (none). Ends with a count of active and
# superseded entries. Skips HTML comment blocks, so the template heading in
# the file's header comment is never listed.
# Run from the project root. Needs only bash and awk.

if [ ! -f decisions.md ]; then
  echo "decisions.md not found in $(pwd); run the scaffold-decisions skill to create it." >&2
  exit 1
fi

awk '
  function flush() {
    if (heading == "") return
    if (superseded) { n_superseded++; return }
    n_active++
    print heading
    print "  Who: " (who == "" ? "(none)" : who)
    print "  Check: " (check == "" ? "(none)" : check)
    print "  Ref: " (ref == "" ? "(none)" : ref)
    print ""
  }
  function value(line, label) {
    sub("^\\*\\*" label ":\\*\\*[[:space:]]*", "", line)
    sub("[[:space:]]+$", "", line)
    return line
  }
  /<!--/ { in_comment = 1 }
  in_comment { if (/-->/) in_comment = 0; next }
  /^### / {
    flush()
    heading = substr($0, 5); sub("[[:space:]]+$", "", heading)
    superseded = 0; who = ""; check = ""; ref = ""
    next
  }
  heading == "" { next }
  /^\*\*Status:\*\*[[:space:]]*superseded/ { superseded = 1; next }
  /^\*\*Who:\*\*/   { who = value($0, "Who"); next }
  /^\*\*Check:\*\*/ { check = value($0, "Check"); next }
  /^\*\*Ref:\*\*/   { ref = value($0, "Ref"); next }
  END {
    flush()
    printf "%d active, %d superseded\n", n_active, n_superseded
  }
' decisions.md
