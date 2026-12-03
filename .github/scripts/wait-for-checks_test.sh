#!/usr/bin/env bash
# Tests wait-for-checks.sh against a fake `gh pr checks` that answers from a
# script of answers, and a fake `gh pr view` that does so for whether the PR
# merges cleanly. make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"

# The fake `gh pr checks <pr>` gives the next answer in $tmp/answers, each a
# line `<exit code> <output>`, and the last one again once they run out. It
# counts its calls in $tmp/calls. The fake `gh pr view <pr>` gives the line of
# $tmp/mergeable for the latest of those calls, and its last one likewise.
cat >"$tmp/bin/gh" <<'FAKE'
#!/usr/bin/env bash
if [ "$*" = "pr view 35 --json mergeable --jq .mergeable" ]; then
  mergeable=$(sed -n "$(cat "$FAKE_DIR/calls")p" "$FAKE_DIR/mergeable")
  [ -n "$mergeable" ] || mergeable=$(tail -n 1 "$FAKE_DIR/mergeable")
  echo "$mergeable"
  exit 0
fi
[ "$1 $2 $3" = "pr checks 35" ] || { echo "fake gh: unsupported: $*" >&2; exit 1; }
calls=$(($(cat "$FAKE_DIR/calls") + 1))
echo "$calls" >"$FAKE_DIR/calls"
answer=$(sed -n "${calls}p" "$FAKE_DIR/answers")
[ -n "$answer" ] || answer=$(tail -n 1 "$FAKE_DIR/answers")
printf '%s\n' "${answer#* }"
exit "${answer%% *}"
FAKE
chmod +x "$tmp/bin/gh"
export FAKE_DIR=$tmp

# answers <line>...: what gh answers, call by call.
answers() {
  printf '%s\n' "$@" >"$tmp/answers"
  echo 0 >"$tmp/calls"
  echo MERGEABLE >"$tmp/mergeable"
}
# mergeable <word>...: what GitHub says of the PR's merge at each of those calls.
mergeable() { printf '%s\n' "$@" >"$tmp/mergeable"; }
wait_for() { bash "$here/wait-for-checks.sh" 35 >"$tmp/stdout" 2>"$tmp/stderr"; }
exits() {
  local want=$1 got=0
  wait_for || got=$?
  [ "$got" -eq "$want" ]
}
calls() { test "$(cat "$tmp/calls")" = "$1"; }

export WAIT_SECONDS=60 WAIT_INTERVAL=0
answers '0 make check	pass	2m'
check "checks that passed exit 0" exits 0
check "after one look" calls 1
check "and print the checks" printed 'make check	pass	2m'
check "and say so" printed 'every check of PR #35 passed'

answers '8 make e2e	pending' '8 make e2e	pending' '0 make e2e	pass'
check "pending checks are waited for" exits 0
check "looking again until none is pending" calls 3
check "the last look is what it prints" printed 'make e2e	pass'

answers '8 make e2e	pending' '1 make e2e	fail'
check "a failed check exits 1" exits 1
check "as soon as it fails" calls 2
check "and says so" printed 'a check of PR #35 failed, or gh did (exit 1)'

answers "1 no checks reported on the 'ticket/15-decisions' branch" '0 make check	pass'
check "checks GitHub does not list yet count as pending" exits 0
check "so it looks again" calls 2

answers "1 no checks reported on the 'ticket/15-decisions' branch"
mergeable CONFLICTING
check "a PR without checks that conflicts with main exits 2" exits 2
check "at the second look that finds the conflict" calls 2
check "and says so" printed 'PR #35 conflicts with main, so GitHub starts no checks'

answers "1 no checks reported on the 'ticket/15-decisions' branch" \
  "1 no checks reported on the 'ticket/15-decisions' branch" '0 make check	pass'
mergeable CONFLICTING UNKNOWN
check "a conflict GitHub no longer reports at the next look is waited out" exits 0
check "until the checks are there" calls 3

answers '8 make e2e	pending' '0 make e2e	pass'
mergeable CONFLICTING
check "checks that run are waited for in spite of a conflict" exits 0

answers '4 HTTP 502: Bad Gateway'
check "gh failing in another way exits 1" exits 1
check "naming its exit code" printed '(exit 4)'

answers '2 cancelled'
check "gh exiting 2 is no conflict, and exits 1 too" exits 1

export WAIT_SECONDS=0 WAIT_INTERVAL=1
answers '8 make e2e	pending'
check "a check pending when the time is up exits 8" exits 8
check "without waiting past it" calls 1
check "and says to run it again" printed 'still pending after 0s: run this again'

answers "1 no checks reported on the 'ticket/15-decisions' branch"
check "so do checks GitHub still does not list" exits 8

finish
