#!/usr/bin/env bash
# Tests keep-e2e-failures.sh against a fake xcrun that reports the summary the
# test prepared, and checks the repo around it: that the classes it lists
# launch the app on the Stand-ins alone, that it lists each class that does,
# and that CI uploads what it keeps, not the result bundle itself. make check
# runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
source "$here/lib/testing.sh"

# The fake `xcrun xcresulttool get test-results summary` prints $FAKE_SUMMARY,
# and `... tests` prints $FAKE_TESTS; each fails when its text is empty, as on
# a bundle it cannot read.
cat >"$tmp/bin/xcrun" <<'FAKE'
#!/usr/bin/env bash
case "$1 $2 $3 $4" in
  "xcresulttool get test-results summary") answer=$FAKE_SUMMARY ;;
  "xcresulttool get test-results tests") answer=$FAKE_TESTS ;;
  *) echo "fake xcrun: unsupported: $*" >&2; exit 1 ;;
esac
[ -n "$answer" ] || { echo "fake xcrun: cannot read the bundle" >&2; exit 1; }
printf '%s\n' "$answer"
FAKE
chmod +x "$tmp/bin/xcrun"

# The test cases of $FAKE_TESTS, nested as xcresulttool nests them.
cases='[]'
tests_are() {
  FAKE_TESTS=$(jq -c -n --argjson cases "$cases" '{testNodes: [{nodeType: "Test Plan", result: "Failed", children: [
    {nodeType: "UI test bundle", result: "Failed", children: [{nodeType: "Test Suite", children: $cases}]}]}]}')
  export FAKE_TESTS
}

# failed <identifier>...: the run failed these tests, each with one failure, on
# both attempts.
failed() {
  local failures='[]' id
  cases='[]'
  for id; do
    failures=$(jq -c --arg id "$id" '. + [{testName: ($id | split("/")[-1]), targetName: "PhotoDupCleanerUITests", failureText: "failed in \($id)", testIdentifier: 0, testIdentifierString: $id}]' <<<"$failures")
    cases=$(jq -c --arg id "$id" '. + [{nodeType: "Test Case", nodeIdentifier: $id, result: "Failed", children: [
      {nodeType: "Repetition", name: "First Run", result: "Failed", children: [{nodeType: "Failure Message", name: "failed in \($id)"}]},
      {nodeType: "Repetition", name: "Retry 1", result: "Failed", children: [{nodeType: "Failure Message", name: "failed in \($id)"}]}]}]' <<<"$cases")
  done
  FAKE_SUMMARY=$(jq -c --argjson failures "$failures" -n '{result: "Failed", failedTests: ($failures | length), testFailures: $failures}')
  export FAKE_SUMMARY
  tests_are
}

# retried <identifier>...: and these tests failed their first attempt and then
# passed their retry, which the summary counts as passed, as Xcode does.
retried() {
  local id
  for id; do
    cases=$(jq -c --arg id "$id" '. + [{nodeType: "Test Case", nodeIdentifier: $id, result: "Passed", details: "⚠️ Passed after 1 retry", children: [
      {nodeType: "Repetition", name: "First Run", result: "Failed", children: [{nodeType: "Failure Message", name: "failed in \($id)"}]},
      {nodeType: "Repetition", name: "Retry 1", result: "Passed"}]}]' <<<"$cases")
  done
  tests_are
}
keep() {
  rm -rf "$tmp/out"
  mkdir -p "$tmp/e2e.xcresult"
  echo recording >"$tmp/e2e.xcresult/data"
  bash "$here/keep-e2e-failures.sh" "$tmp/e2e.xcresult" "$tmp/out" >"$tmp/stdout" 2>"$tmp/stderr"
}
kept_the_bundle() { test "$(cat "$tmp/out/e2e.xcresult/data" 2>/dev/null)" = recording; }
listed() { grep -qF -- "$1" "$tmp/out/failures.txt"; }

failed 'PhotoGroupsScreenTests/testA()' 'AccessScreenTests/testB()'
check "failures of the Stand-in tests alone keep the bundle" keep
check "a copy of it, in the folder" kept_the_bundle
check "each failure is listed" listed 'PhotoGroupsScreenTests/testA(): failed in PhotoGroupsScreenTests/testA()'
check "the other too" listed 'AccessScreenTests/testB(): failed in AccessScreenTests/testB()'
check "and shown in the log" printed 'AccessScreenTests/testB(): failed in'

failed 'PhotoGroupsScreenTests/testA()' 'RealLibraryTests/testC()'
check "a failure of the real library's tests" keep
check "keeps the bundle out" fails kept_the_bundle
check "still lists every failure" listed 'PhotoGroupsScreenTests/testA(): failed in'
check "the real library's too" listed 'RealLibraryTests/testC(): failed in'
check "and says why" listed "keeping no result bundle: RealLibraryTests may show the simulator's own photos"

failed 'NewScreenTests/testD()' 'RealLibraryTests/testC()' 'RealLibraryTests/testE()'
keep
check "so does one of a class not on the list" fails kept_the_bundle
check "and the reason names each class once" listed 'keeping no result bundle: NewScreenTests, RealLibraryTests may'

failed 'PhotoGroupsScreenTests/testA()'
retried 'RealLibraryTests/testC()'
keep
check "so does a test of the real library that failed before its retry passed" fails kept_the_bundle
check "since its failed attempt's recording is in the bundle" listed "keeping no result bundle: RealLibraryTests may show"
check "and failures.txt lists it" listed 'RealLibraryTests/testC(): failed an attempt, then passed its retry'

failed 'PhotoGroupsScreenTests/testA()'
retried 'AccessScreenTests/testB()'
check "a Stand-in test that passed its retry" keep
check "keeps the bundle" kept_the_bundle
check "and is listed too" listed 'AccessScreenTests/testB(): failed an attempt, then passed its retry'

failed ''
keep
check "so does a failure that names no test" fails kept_the_bundle
check "which the reason says" listed 'a failure that names no test may'

# As CI saw it, when the test runner crashed before the first test.
failed 'PhotoDupCleanerUITests-Runner (17770) encountered an error (The test runner crashed while preparing to run tests: PhotoDupCleanerUITests-Runner at -[XCTWaiter(StallHandling) handleStalledWait:])'
keep
check "so does the test runner's crash" fails kept_the_bundle
check "which counts as a failure that names no test" listed 'keeping no result bundle: a failure that names no test may'

FAKE_SUMMARY='{"result": "Failed", "failedTests": 2, "testFailures": []}'
cases='[]'
tests_are
keep
check "so do failed tests the bundle names none of" fails kept_the_bundle
check "which the reason says too" listed '2 test(s) failed, and the bundle names none'

FAKE_SUMMARY='{"result": "Passed", "failedTests": 0, "testFailures": []}'
keep
check "a run whose tests all passed, failed later, keeps the bundle" kept_the_bundle

FAKE_SUMMARY=''
check "a bundle that cannot be read" keep
check "is kept out" fails kept_the_bundle
check "which failures.txt says" listed 'keeping no result bundle: it cannot be read'

failed 'PhotoGroupsScreenTests/testA()'
FAKE_TESTS=''
keep
check "so is one whose tests cannot be listed, since a retried test may hide there" fails kept_the_bundle

rm -rf "$tmp/e2e.xcresult" "$tmp/out"
check "without a result bundle, it keeps nothing and goes on" bash "$here/keep-e2e-failures.sh" "$tmp/e2e.xcresult" "$tmp/out"
check "and the folder stays empty" test -z "$(ls "$tmp/out")"

# The repo. Each class on the list launches the app through onStandIns alone:
# XCUIApplication() without arguments, or onTheSimulatorsLibrary, launches it
# on the simulator's own library. A class whose file is not there yet is
# skipped.
classes=$(sed -nE 's/^stand_in_classes=\((.*)\)$/\1/p' "$here/keep-e2e-failures.sh")
check "the script lists the Stand-in classes" test -n "$classes"
for class in $classes; do
  file=$(grep -lE "class $class: XCTestCase" "$root"/App/PhotoDupCleanerUITests/*.swift || true)
  [ -n "$file" ] || continue
  check "$class launches the app on the Stand-ins alone" fails grep -qE 'XCUIApplication\(\)|onTheSimulatorsLibrary' "$file"
done
check "RealLibraryTests is not on the list" fails grep -qw RealLibraryTests <<<"$classes"

# And the other way round: each class whose file launches the app through
# onStandIns alone is on the list, or a failure of one of its tests would keep
# the bundle out for nothing.
found=0
for file in "$root"/App/PhotoDupCleanerUITests/*.swift; do
  grep -qF 'onStandIns(' "$file" || continue
  ! grep -qE 'XCUIApplication\(\)|onTheSimulatorsLibrary' "$file" || continue
  for class in $(sed -nE 's/^.*class ([A-Za-z0-9_]+): XCTestCase.*$/\1/p' "$file"); do
    found=$((found + 1))
    check "$class, which launches the app on the Stand-ins alone, is on the list" grep -qw -- "$class" <<<"$classes"
  done
done
check "the UI tests have classes that launch the app on the Stand-ins alone" test "$found" -gt 0

e2e=$(block "$root/.github/workflows/ci.yml" '  e2e:')
check "CI runs the script on a failed make e2e" grep -qF 'bash .github/scripts/keep-e2e-failures.sh .build/e2e.xcresult .build/e2e-failures' <<<"$e2e"
check "and uploads what it keeps" grep -qE 'path: \.build/e2e-failures/?$' <<<"$e2e"
check "never the result bundle itself" fails grep -qE 'path: .*e2e\.xcresult' <<<"$e2e"

finish
