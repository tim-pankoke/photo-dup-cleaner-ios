#!/usr/bin/env bash
# Tests export-screenshots.sh against a fake xcrun that exports the files and
# the manifest the test prepared. make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"

# The fake `xcrun xcresulttool export attachments` copies $FAKE_EXPORT into the
# output path it is given.
cat >"$tmp/bin/xcrun" <<'FAKE'
#!/usr/bin/env bash
[ "$1 $2 $3" = "xcresulttool export attachments" ] || { echo "fake xcrun: unsupported: $*" >&2; exit 1; }
while [ $# -gt 0 ]; do
  [ "$1" != --output-path ] || out=$2
  shift
done
cp "$FAKE_EXPORT"/* "$out/"
FAKE
chmod +x "$tmp/bin/xcrun"
export FAKE_EXPORT=$tmp/export
uuid=4A24A56D-252E-4969-9807-CCC85AD9E1F6

# exported <name>...: the result bundle holds one screenshot per name, and one
# attachment that is no image.
exported() {
  rm -rf "$tmp/export" "$tmp/out"
  mkdir "$tmp/export"
  local attachments='[{exportedFileName: "log.txt", suggestedHumanReadableName: "log_0_\($uuid).txt"}]' n=0
  for name; do
    echo "image of $name" >"$tmp/export/file-$n.png"
    attachments+=" + [{exportedFileName: \"file-$n.png\", suggestedHumanReadableName: \"${name}_0_\(\$uuid).png\"}]"
    n=$((n + 1))
  done
  echo text >"$tmp/export/log.txt"
  jq -n --arg uuid "$uuid" "[{attachments: ($attachments)}]" >"$tmp/export/manifest.json"
  mkdir -p "$tmp/bundle.xcresult"
}
export_them() { bash "$here/export-screenshots.sh" "$tmp/bundle.xcresult" "$tmp/out" >"$tmp/stdout" 2>"$tmp/stderr"; }

exported 01-home 02-scan_results
check "the screenshots are exported" export_them
check "each under the name its test gave it" test "$(cat "$tmp/out/01-home.png")" = 'image of 01-home'
check "a name with an underscore stays whole" test -f "$tmp/out/02-scan_results.png"
check "only the screenshots are exported" test "$(ls "$tmp/out" | wc -l | tr -d ' ')" = 2
check "it says how many" printed 'exported 2 screenshot(s)'

exported 01-home 01-home
check "two screenshots of one name fail" fails export_them
check "the failure names it" said "two screenshots are named '01-home'"

# As make e2e's retry leaves it: the first test failed after two screenshots,
# and its retry passed after keeping one of them again, with its recording;
# the second test passed at once.
rm -rf "$tmp/export" "$tmp/out"
mkdir "$tmp/export"
for file in first-home first-detail retry-home other-scan; do echo "image of $file" >"$tmp/export/$file.png"; done
echo video >"$tmp/export/recording.mp4"
jq -n --arg uuid "$uuid" '[
  {testIdentifier: "PhotoGroupsScreenTests/testA()", attachments: [
    {exportedFileName: "first-home.png", suggestedHumanReadableName: "01-home_0_\($uuid).png", repetitionNumber: 1},
    {exportedFileName: "first-detail.png", suggestedHumanReadableName: "02-detail_0_\($uuid).png", repetitionNumber: 1},
    {exportedFileName: "recording.mp4", suggestedHumanReadableName: "Screen Recording.mp4", repetitionNumber: 1},
    {exportedFileName: "retry-home.png", suggestedHumanReadableName: "01-home_0_\($uuid).png", repetitionNumber: 2}]},
  {testIdentifier: "AccessScreenTests/testB()", attachments: [
    {exportedFileName: "other-scan.png", suggestedHumanReadableName: "03-scan_0_\($uuid).png", repetitionNumber: 1}]}
]' >"$tmp/export/manifest.json"
mkdir -p "$tmp/bundle.xcresult"
check "a retried test's screenshots of one name are exported" export_them
check "from its last attempt" test "$(cat "$tmp/out/01-home.png")" = 'image of retry-home'
check "and none its last attempt did not keep" test ! -e "$tmp/out/02-detail.png"
check "while each other test keeps its own" test "$(cat "$tmp/out/03-scan.png")" = 'image of other-scan'
check "which makes two" printed 'exported 2 screenshot(s)'

exported '../escape'
check "a name that is a path fails" fails export_them
check "and nothing is written outside the folder" test ! -e "$tmp/escape.png"

exported
check "a run without screenshots exports none" export_them
check "and leaves the folder empty" test -z "$(ls "$tmp/out")"

rm -rf "$tmp/bundle.xcresult" "$tmp/out"
check "without a result bundle, it exports nothing and goes on" export_them
check "and still makes the folder" test -d "$tmp/out"

finish
