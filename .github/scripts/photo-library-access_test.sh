#!/usr/bin/env bash
# Tests what the app declares to iOS about its Access to the photo library
# (spec 0001, "The photo library protocol"), in Debug and Release: the purpose
# string that iOS's alert shows (spec 0002, "The name and the icon"), the key
# that keeps iOS from asking about the selected Photos on its own, and the link
# to PhotosUI, whose picker the app presents. make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"
root=$(cd "$here/../.." && pwd)

purpose='Photo Cleaner looks through the photos on this iPhone to find similar ones. They never leave your device.'

# key <plist> <key> prints the value of the key, or nothing.
key() { plutil -extract "$2" raw -o - "$1" 2>/dev/null || true; }

for configuration in Debug Release; do
  settings=$(app_settings "$root" "$configuration")
  check "$configuration generates the Info.plist, with the keys of the file it names merged in" \
    test "$(setting "$settings" GENERATE_INFOPLIST_FILE)" = YES
  file=$(setting "$settings" INFOPLIST_FILE)
  plist="$(setting "$settings" SRCROOT)/$file"
  check "$configuration names an Info.plist file that exists" test -n "$file" -a -f "$plist"
  check "whose purpose string is the spec's" test "$(key "$plist" NSPhotoLibraryUsageDescription)" = "$purpose"
  check "and which keeps iOS from asking about the selected Photos on its own" \
    test "$(key "$plist" PHPhotoLibraryPreventAutomaticLimitedAccessAlert)" = true
  # The picker is a method PhotosUI adds to PHPhotoLibrary, which no symbol
  # of the app names, so the linker drops PhotosUI unless told to link it, and
  # the app crashes on the first tap of the button.
  check "$configuration links PhotosUI, whose picker the app presents" \
    grep -qE '(^| )-framework PhotosUI( |$)' <<<"$(setting "$settings" OTHER_LDFLAGS)"
done

finish
