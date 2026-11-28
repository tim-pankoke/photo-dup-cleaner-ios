#!/usr/bin/env bash
# Tests check-xcode.sh against a fake xcodebuild that reports a version.
# make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"

pinned=$(tr -d '[:space:]' <"$here/../../.xcode-version")
cat >"$tmp/bin/xcodebuild" <<'FAKE'
#!/usr/bin/env bash
printf 'Xcode %s\nBuild version 1A1\n' "$FAKE_XCODE"
FAKE
chmod +x "$tmp/bin/xcodebuild"

# selected <version>: the check with that Xcode selected.
selected() { FAKE_XCODE=$1 bash "$here/check-xcode.sh" 2>"$tmp/stderr"; }

check ".xcode-version pins a version" grep -qxE '[0-9]+\.[0-9]+(\.[0-9]+)?' "$here/../../.xcode-version"
check "the pinned Xcode passes" selected "$pinned"
check "another Xcode fails" fails selected 1.0
check "the failure names the pinned version" said "Xcode $pinned"
check "and the selected one" said 'Xcode 1.0 is selected'
check "a version that only starts like the pinned one fails" fails selected "${pinned}1"

finish
