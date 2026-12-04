#!/usr/bin/env bash
# Tests what the app declares to iOS for the continued task of a Scan (spec
# 0002, "The Scan in the background"), in Debug and Release: the identifier of
# its tasks, prefixed with the bundle ID, among the identifiers iOS permits; no
# background mode, since the SDK names none for a continued processing task
# (BGTask.h names "processing" for a processing task and "fetch" for an app
# refresh task); and no request of the GPU, neither in the app's code nor by
# the entitlement it would need. make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"
root=$(cd "$here/../.." && pwd)

# key <plist> <key> prints the value of the key as JSON, or nothing.
key() { plutil -extract "$2" json -o - "$1" 2>/dev/null || true; }

for configuration in Debug Release; do
  settings=$(app_settings "$root" "$configuration")
  bundle_id=$(setting "$settings" PRODUCT_BUNDLE_IDENTIFIER)
  plist="$(setting "$settings" SRCROOT)/$(setting "$settings" INFOPLIST_FILE)"
  check "$configuration names an Info.plist file that exists" test -f "$plist"
  check "which permits the tasks of the Scan alone, by their identifier with the bundle ID's setting" \
    test "$(key "$plist" BGTaskSchedulerPermittedIdentifiers)" = '["$(PRODUCT_BUNDLE_IDENTIFIER).scan.*"]'
  check "$configuration expands the setting in the Info.plist" \
    test "$(setting "$settings" INFOPLIST_EXPAND_BUILD_SETTINGS)" = YES
  check "into the bundle ID, $bundle_id" test "$bundle_id" = de.tim-pankoke.PhotoDupCleaner
  check "$configuration declares no background mode" \
    test -z "$(key "$plist" UIBackgroundModes)$(setting "$settings" INFOPLIST_KEY_UIBackgroundModes)"
  check "$configuration has no entitlements, so none for the GPU in the background" \
    test -z "$(setting "$settings" CODE_SIGN_ENTITLEMENTS)"
done

check "no Swift file of the app asks iOS for more than the default resources, such as the GPU" \
  fails grep -rnE --include='*.swift' 'requiredResources|\.gpu\b' "$root/App/PhotoDupCleaner"
check "no entitlements file in the app" \
  test -z "$(find "$root/App" -name '*.entitlements' -print -quit)"

finish
