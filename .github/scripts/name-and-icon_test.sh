#!/usr/bin/env bash
# Tests the app's name and icon (spec 0002, "The name and the icon"), in Debug
# and Release: the name that iOS shows, which the app's own texts read from its
# Info.plist, beside the bundle ID and the module, which keep theirs, and the
# icon, which compiles without a warning. The build fails on the warnings of
# Swift and C alone, not on those of the asset catalog's compiler, so the test
# compiles the icon by itself. make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"
root=$(cd "$here/../.." && pwd)

for configuration in Debug Release; do
  settings=$(app_settings "$root" "$configuration")
  check "$configuration shows the app as \"Photo Cleaner\"" \
    test "$(setting "$settings" INFOPLIST_KEY_CFBundleDisplayName)" = 'Photo Cleaner'
  check "and keeps its bundle ID" \
    test "$(setting "$settings" PRODUCT_BUNDLE_IDENTIFIER)" = de.tim-pankoke.PhotoDupCleaner
  check "and its module" test "$(setting "$settings" PRODUCT_MODULE_NAME)" = PhotoDupCleaner
  check "its icon is AppIcon" \
    test "$(setting "$settings" ASSETCATALOG_COMPILER_APPICON_NAME)" = AppIcon
done

# The texts that name the app read its display name (Bundle.displayName), so
# that they change with the build setting.
check "no Swift file of the app writes out its name" \
  fails grep -rnF --include='*.swift' 'Photo Cleaner' "$root/App/PhotoDupCleaner"

# compiles <icon> <iOS> compiles the Icon Composer document for an iPhone with
# that iOS or later, as the build does, with the compiler's report in
# $tmp/report.plist and the keys it adds to the app's Info.plist in
# $tmp/icon.plist.
compiles() {
  mkdir "$tmp/compiled"
  xcrun actool "$1" --compile "$tmp/compiled" --app-icon AppIcon \
    --platform iphoneos --target-device iphone --minimum-deployment-target "$2" \
    --output-partial-info-plist "$tmp/icon.plist" --output-format xml1 \
    --errors --warnings --notices >"$tmp/report.plist" 2>"$tmp/stderr"
}

# remarks prints the report's errors, warnings and notices: all it holds
# besides the files compiled.
remarks() {
  plutil -convert json -o - "$tmp/report.plist" |
    jq -c 'del(.["com.apple.actool.compilation-results"]) | to_entries[]'
}

icon=$root/App/PhotoDupCleaner/AppIcon.icon
check "the icon is an Icon Composer document in the app target's folder" test -f "$icon/icon.json"
check "which compiles for the project's minimum iOS" \
  compiles "$icon" "$(setting "$settings" IPHONEOS_DEPLOYMENT_TARGET)"
check "without an error, a warning or a notice" test -z "$(remarks | tee /dev/stderr)"
check "into the app's icon" grep -qF '<string>AppIcon</string>' "$tmp/icon.plist"

finish
