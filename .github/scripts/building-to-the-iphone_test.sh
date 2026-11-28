#!/usr/bin/env bash
# Tests what the User needs to build the app to the iPhone and check it there
# (spec 0001, "Building to the iPhone" and "What the User checks on the
# iPhone"). make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"
root=$(cd "$here/../.." && pwd)

ignored() { git -C "$root" check-ignore -q "$1"; }
check "git ignores App/Local.xcconfig, which holds the User's development team" ignored App/Local.xcconfig
check "but not App/Project.xcconfig, which includes it" fails ignored App/Project.xcconfig

# The project's settings are read on a copy of App/ and Core/, the package the
# project needs, so that the test writes no App/Local.xcconfig into the working
# tree, and the User's own never comes along. The hidden directories hold
# builds, such as SwiftPM's in Core/.build/.
copy=$tmp/copy
mkdir "$copy"
rsync -a --exclude '.*' --exclude Local.xcconfig "$root/App" "$root/Core" "$copy/"

# team <configuration>: the development team that xcodebuild reports for the
# app of the copy, built for an iPhone in that configuration, or "none". It
# prints nothing where xcodebuild reports no app.
team() {
  xcodebuild -project "$copy/App/PhotoDupCleaner.xcodeproj" -scheme PhotoDupCleaner \
    -derivedDataPath "$tmp/DerivedData" -destination 'generic/platform=iOS' -configuration "$1" \
    -showBuildSettings -json 2>"$tmp/stderr" |
    jq -r '.[] | select(.target == "PhotoDupCleaner") | .buildSettings.DEVELOPMENT_TEAM // "" |
      if . == "" then "none" else . end'
}
# reports <configuration> <team>: xcodebuild reports that team for the app.
reports() { [ "$(team "$1")" = "$2" ]; }

# A team chosen in Xcode's Signing & Capabilities lands in project.pbxproj,
# which is public, and fails here.
for configuration in Debug Release; do
  check "without App/Local.xcconfig, $configuration builds with no team, which the simulator needs none of" \
    reports "$configuration" none
done

# An invented team ID, of the ten characters Apple's have.
echo 'DEVELOPMENT_TEAM = A1B2C3D4E5' >"$copy/App/Local.xcconfig"
for configuration in Debug Release; do
  check "with App/Local.xcconfig, $configuration builds with the team it sets" \
    reports "$configuration" A1B2C3D4E5
done

# The docs: the steps, the checklist, and where its findings go.
setup=$root/docs/setup.md
building=$(section "$setup" '## 3. Building to the iPhone')
check "docs/setup.md has the steps to build to the iPhone, with App/Local.xcconfig" \
  grep -qF 'App/Local.xcconfig' <<<"$building"
check "and its one line" grep -qE '^ *DEVELOPMENT_TEAM = [A-Z0-9]{10}$' <<<"$building"
check "CLAUDE.md names App/Local.xcconfig" grep -qF 'App/Local.xcconfig' "$root/CLAUDE.md"

# The names of the checklist's items, as in "1. **A full Scan**: ...", and
# the headings of the findings, one each.
checklist=$(section "$setup" '## 4. Checking the app on the iPhone' | sed -nE 's/^[0-9]+\. \*\*([^*]+)\*\*.*/\1/p')
calibration=$root/docs/research/calibration.md
findings=$(sed -nE 's/^## (.+)/\1/p' "$calibration" 2>/dev/null || true)
check "docs/setup.md has the User's checklist on the iPhone, of seven items" test "$(wc -l <<<"$checklist")" -eq 7
check "docs/research/calibration.md takes its findings" test -f "$calibration"
check "with a heading for each item, in its order" test "$findings" = "$checklist"

finish
