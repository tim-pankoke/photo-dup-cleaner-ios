#!/usr/bin/env bash
# Tests what the app declares to iOS about its Access to the photo library
# (spec 0001, "The photo library protocol"), in Debug and Release: the purpose
# string that iOS's alert shows, the key that keeps iOS from asking about the
# selected Photos on its own, and the link to PhotosUI, whose picker the app
# presents. make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"
root=$(cd "$here/../.." && pwd)

purpose='Photo Dup Cleaner looks through the photos on this iPhone to find duplicates. They never leave your device.'

# settings <configuration> writes the app target's build settings in that
# configuration, as xcodebuild reports them, to $tmp/<configuration>.json.
settings() {
  xcodebuild -project "$root/App/PhotoDupCleaner.xcodeproj" -scheme PhotoDupCleaner \
    -derivedDataPath "$tmp/DerivedData" -destination 'generic/platform=iOS' -configuration "$1" \
    -showBuildSettings -json 2>"$tmp/stderr" |
    jq '.[] | select(.target == "PhotoDupCleaner") | .buildSettings' >"$tmp/$1.json"
}

# setting <configuration> <name> prints the build setting, or nothing.
setting() { jq -r --arg name "$2" '.[$name] // ""' "$tmp/$1.json"; }

# key <plist> <key> prints the value of the key, or nothing.
key() { plutil -extract "$2" raw -o - "$1" 2>/dev/null || true; }

for configuration in Debug Release; do
  settings "$configuration"
  check "$configuration generates the Info.plist, with the keys of the file it names merged in" \
    test "$(setting "$configuration" GENERATE_INFOPLIST_FILE)" = YES
  file=$(setting "$configuration" INFOPLIST_FILE)
  plist="$(setting "$configuration" SRCROOT)/$file"
  check "$configuration names an Info.plist file that exists" test -n "$file" -a -f "$plist"
  check "whose purpose string is the spec's" test "$(key "$plist" NSPhotoLibraryUsageDescription)" = "$purpose"
  check "and which keeps iOS from asking about the selected Photos on its own" \
    test "$(key "$plist" PHPhotoLibraryPreventAutomaticLimitedAccessAlert)" = true
  # The picker is a method PhotosUI adds to PHPhotoLibrary, which no symbol
  # of the app names, so the linker drops PhotosUI unless told to link it, and
  # the app crashes on the first tap of the button.
  check "$configuration links PhotosUI, whose picker the app presents" \
    grep -qE '(^| )-framework PhotosUI( |$)' <<<"$(setting "$configuration" OTHER_LDFLAGS)"
done

finish
