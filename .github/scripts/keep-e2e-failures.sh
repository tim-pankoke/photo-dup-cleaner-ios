#!/usr/bin/env bash
# Puts in <dir> what CI keeps of a failed make e2e run: failures.txt, each
# failed test with its failure, and a copy of the result bundle, which Xcode
# opens with each failed test's log and screen recording. The bundle is kept
# only when every failed test is of a class on the list below. The repo is
# public, and so are its artifacts. The other tests read the simulator's own
# library (ADR 0003), whose stock photos are Apple's, and a recording of one
# shows them, in iOS's alert for Access and on the app's screens. What such a
# test leaves on the screen can show up in the next test's recording too, so
# one failure of it keeps the whole bundle out.
#
# The bundle holds a test's recording only when the test failed: Xcode's
# default, which the scheme keeps. make e2e runs a failed test once more, and
# the recording of an attempt that failed stays in the bundle when the retry
# passes, so such a test counts here as a failed one.
#
# Usage: keep-e2e-failures.sh <result bundle> <dir>
# Needs: xcrun (Xcode) and jq.
set -euo pipefail

# The classes whose tests launch the app on the Stand-ins alone, through
# XCUIApplication.onStandIns. keep-e2e-failures_test.sh checks that none of
# them launches it any other way, and that each class that launches it through
# onStandIns alone is on the list. A class not listed, such as
# RealLibraryTests, keeps its run's bundle out.
stand_in_classes=(AccessScreenTests CelebrationOfADeletionTests CelebrationsTests ColorsAndTitlesTests DecisionsTests DeletingTests FullScreenViewTests HomeScreenTests KeepMarkTests ListsWhileTheAppWorksTests NumberOfPhotoGroupsTests OpeningTheAppTests OrderTests PhotoGroupScreenTests PhotoGroupsScreenTests PlainWordsTests ReviewingTests ScanInTheBackgroundTests SettingsTests SwipeToReviewTests TabsTests)

bundle=$1
dir=$2
mkdir -p "$dir"
# A run that failed before its first test leaves no result bundle.
[ -e "$bundle" ] || { echo "no result bundle at $bundle: nothing to keep"; exit 0; }

summary=$(mktemp)
tests=$(mktemp)
trap 'rm -f "$summary" "$tests"' EXIT
if ! xcrun xcresulttool get test-results summary --path "$bundle" >"$summary" ||
  ! xcrun xcresulttool get test-results tests --path "$bundle" >"$tests"; then
  echo "keeping no result bundle: it cannot be read, so which tests failed is unknown" | tee "$dir/failures.txt"
  exit 0
fi

# The tests that failed an attempt and then passed their retry: the summary
# counts them as passed and lists none of their failures.
retried=$(jq -r '.. | objects | select(.nodeType? == "Test Case" and .result == "Passed")
  | select(any(.children[]?; .nodeType == "Repetition" and .result == "Failed")) | .nodeIdentifier' "$tests")

{
  jq -r '.testFailures // [] | .[] | "\(.testIdentifierString): \(.failureText)"' "$summary"
  [ -z "$retried" ] || sed 's/$/: failed an attempt, then passed its retry/' <<<"$retried"
} >"$dir/failures.txt"
cat "$dir/failures.txt"

# The classes of the failed tests that are not on the list. A failure that
# names no test, such as the test runner's crash before the first test, whose
# identifier is a sentence without a <class>/<test>, counts as one.
unlisted=$({
  jq -r '.testFailures // [] | .[] | .testIdentifierString // ""' "$summary"
  [ -z "$retried" ] || printf '%s\n' "$retried"
} | awk '/^[A-Za-z0-9_]+\// { sub(/\/.*/, ""); print; next } { print "a failure that names no test" }' |
  sort -u | grep -vxF -f <(printf '%s\n' "${stand_in_classes[@]}") | paste -sd ',' - | sed 's/,/, /g' || true)
failed=$(jq '.failedTests // 0' "$summary")
named=$(jq '.testFailures // [] | length' "$summary")
if [ -n "$unlisted" ]; then
  echo "keeping no result bundle: $unlisted may show the simulator's own photos (keep-e2e-failures.sh)" | tee -a "$dir/failures.txt"
elif [ "$failed" -gt 0 ] && [ "$named" -eq 0 ]; then
  echo "keeping no result bundle: $failed test(s) failed, and the bundle names none" | tee -a "$dir/failures.txt"
else
  cp -R "$bundle" "$dir/"
  echo "kept the result bundle in $dir"
fi
