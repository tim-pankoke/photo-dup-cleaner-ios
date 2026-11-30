#!/usr/bin/env bash
# Tests retried-tests.sh against a fake xcrun that lists the tests the test
# prepared, nested as xcresulttool nests them, and checks that make e2e runs
# it. make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
source "$here/lib/testing.sh"

# The fake `xcrun xcresulttool get test-results tests` prints $FAKE_TESTS, or
# fails when it is empty, as on a bundle it cannot read.
cat >"$tmp/bin/xcrun" <<'FAKE'
#!/usr/bin/env bash
[ "$1 $2 $3 $4" = "xcresulttool get test-results tests" ] || { echo "fake xcrun: unsupported: $*" >&2; exit 1; }
[ -n "$FAKE_TESTS" ] || { echo "fake xcrun: cannot read the bundle" >&2; exit 1; }
printf '%s\n' "$FAKE_TESTS"
FAKE
chmod +x "$tmp/bin/xcrun"

# A test case: passed at once, failed on both attempts, or passed its retry.
passed() { jq -c -n --arg id "$1" '{nodeType: "Test Case", nodeIdentifier: $id, result: "Passed"}'; }
failed() {
  jq -c -n --arg id "$1" '{nodeType: "Test Case", nodeIdentifier: $id, result: "Failed", children: [
    {nodeType: "Repetition", name: "First Run", result: "Failed"}, {nodeType: "Repetition", name: "Retry 1", result: "Failed"}]}'
}
retried() {
  jq -c -n --arg id "$1" '{nodeType: "Test Case", nodeIdentifier: $id, result: "Passed", details: "⚠️ Passed after 1 retry", children: [
    {nodeType: "Repetition", name: "First Run", result: "Failed", children: [{nodeType: "Failure Message", name: "failed"}]},
    {nodeType: "Repetition", name: "Retry 1", result: "Passed"}]}'
}
# tests <case>...: the bundle holds these test cases, in one suite.
tests() {
  FAKE_TESTS=$(printf '%s\n' "$@" | jq -c -s '{testNodes: [{nodeType: "Test Plan", result: "Failed", children: [
    {nodeType: "UI test bundle", result: "Failed", children: [{nodeType: "Test Suite", result: "Failed", children: .}]}]}]}')
  export FAKE_TESTS
}
mkdir "$tmp/e2e.xcresult"
name_them() { bash "$here/retried-tests.sh" "$tmp/e2e.xcresult" >"$tmp/stdout" 2>"$tmp/stderr"; }
says_nothing() { test ! -s "$tmp/stdout"; }

unset GITHUB_ACTIONS
tests "$(passed 'ClustersScreenTests/testA()')" "$(retried 'CalibrationTests/testB()')" \
  "$(failed 'AccessScreenTests/testC()')" "$(retried 'RealLibraryTests/testD()')"
check "a run with tests that passed only on their retry" name_them
check "says what that means" printed 'passed only on its retry, so it fails some of the time: fix it at its source'
check "and names each" printed '  CalibrationTests/testB()'
check "the other too" printed '  RealLibraryTests/testD()'
check "but no test that passed at once" fails printed 'testA'
check "or failed both attempts, which fails the run anyway" fails printed 'testC'
check "and warns on GitHub Actions only" fails printed '::warning'

export GITHUB_ACTIONS=true
name_them
check "where each is a warning on the run" printed '::warning title=UI test passed only on its retry::CalibrationTests/testB() failed an attempt, then passed its retry'
unset GITHUB_ACTIONS

tests "$(passed 'ClustersScreenTests/testA()')" "$(failed 'AccessScreenTests/testC()')"
check "a run whose tests needed no retry" name_them
check "prints nothing" says_nothing

FAKE_TESTS=''
check "a bundle that cannot be read does not fail make e2e" name_them
check "and it says what is unknown" printed 'which of them passed only on a retry is unknown'

rm -rf "$tmp/e2e.xcresult"
check "without a result bundle, it says nothing and goes on" name_them
check "at all" says_nothing

e2e=$(sed -n '/^e2e:/,/^$/p' "$root/Makefile")
check "make e2e retries a failed test once" grep -qF -- '-retry-tests-on-failure -test-iterations 2' <<<"$e2e"
check "and runs the script on its result bundle" grep -qF 'bash .github/scripts/retried-tests.sh $(RESULT)' <<<"$e2e"

finish
