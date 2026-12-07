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

icon=$root/App/PhotoDupCleaner/AppIcon.icon
check "the icon is an Icon Composer document in the app target's folder" test -f "$icon/icon.json"
check "which compiles for the project's minimum iOS" \
  compiles_assets "$icon" "$(setting "$settings" IPHONEOS_DEPLOYMENT_TARGET)" --app-icon AppIcon
check "without an error, a warning or a notice" test -z "$(remarks | tee /dev/stderr)"
check "into the app's icon" grep -qF '<string>AppIcon</string>' "$tmp/assets.plist"

finish
