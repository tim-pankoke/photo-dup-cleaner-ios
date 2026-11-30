#!/usr/bin/env bash
# Tests wait-for-checks.sh against a fake `gh pr checks` that answers from a
# script of answers. make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"

# The fake `gh pr checks <pr>` gives the next answer in $tmp/answers, each a
# line `<exit code> <output>`, and the last one again once they run out. It
# counts its calls in $tmp/calls.
cat >"$tmp/bin/gh" <<'FAKE'
#!/usr/bin/env bash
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
}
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

answers '4 HTTP 502: Bad Gateway'
check "gh failing in another way exits 1" exits 1
check "naming its exit code" printed '(exit 4)'

export WAIT_SECONDS=0 WAIT_INTERVAL=1
answers '8 make e2e	pending'
check "a check pending when the time is up exits 8" exits 8
check "without waiting past it" calls 1
check "and says to run it again" printed 'still pending after 0s: run this again'

answers "1 no checks reported on the 'ticket/15-decisions' branch"
check "so do checks GitHub still does not list" exits 8

finish
