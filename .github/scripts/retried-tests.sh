#!/usr/bin/env bash
# Names the UI tests in a result bundle that failed an attempt and then passed
# their retry. make e2e runs a failed test once more, so that a test that fails
# now and then, as on CI's simulator, does not fail the run. But a test that
# fails only some of the time depends on timing, the date or the order of the
# tests, which is a bug in the test to fix at its source, and the retry would
# hide it. make e2e runs this after the tests; on GitHub Actions each such test
# is also a warning on the run.
#
# Usage: retried-tests.sh <result bundle>
# Prints nothing when no test needed its retry, and exits 0 either way.
# Needs: xcrun (Xcode) and jq.
set -euo pipefail

bundle=$1
# A run that failed before its first test leaves no result bundle.
[ -e "$bundle" ] || exit 0

if ! tests=$(xcrun xcresulttool get test-results tests --path "$bundle"); then
  echo "cannot list the tests in $bundle, so which of them passed only on a retry is unknown"
  exit 0
fi
# Each such test, a tab, and the first failure of its failed attempt on one
# line: make e2e runs xcodebuild quietly, and a run that passed keeps no
# result bundle on CI, so this is the only place it shows.
retried=$(jq -r '.. | objects | select(.nodeType? == "Test Case" and .result == "Passed")
  | select(any(.children[]?; .nodeType == "Repetition" and .result == "Failed"))
  | [.nodeIdentifier,
     ([.children[] | select(.nodeType == "Repetition" and .result == "Failed")
       | .. | objects | select(.nodeType? == "Failure Message") | .name][0] // "no failure message"
      | gsub("\\s+"; " ") | if length > 300 then .[0:300] + "…" else . end)]
  | @tsv' <<<"$tests")
[ -n "$retried" ] || exit 0

echo "passed only on its retry, so it fails some of the time: fix it at its source"
while IFS=$'\t' read -r test failure; do
  echo "  $test, whose first attempt failed: $failure"
  if [ "${GITHUB_ACTIONS:-}" = true ]; then
    # A workflow command's message escapes %, carriage returns and newlines.
    message="$test failed an attempt, then passed its retry: fix it at its source. It failed: $failure"
    message=${message//%/%25}
    echo "::warning title=UI test passed only on its retry::$message"
  fi
done <<<"$retried"
