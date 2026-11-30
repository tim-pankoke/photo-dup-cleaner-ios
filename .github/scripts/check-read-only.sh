#!/usr/bin/env bash
# check-read-only.sh [<dir>...] fails when the Swift code in the directories,
# by default App/ and Core/ of this repo, uses a way to change the photo
# library outside code that only debug builds compile: the app reads the
# library only, and the rule is in CLAUDE.md, Conventions. Debug builds may,
# as the Readout adds the Seed to the simulator's own library
# (App/PhotoDupCleaner/Seed.swift). make check runs it.
#
# The ways are the rows of the table below: PhotoKit's block of changes, in
# which it makes every change to the library, the requests made in it, and
# UIKit's functions that save to the library. It looks for them outside
# comments and outside debug builds' code, as lib/swift-ways.sh says which
# that is, and names each one it finds as <file>:<line>: <way>: <what it
# found>. It knows no other way, such as a share sheet, in which the User
# saves a Photo and the app none. A new way gets a row in the table and a test
# in check-read-only_test.sh; CLAUDE.md points to the table and lists no way.
set -euo pipefail

source "$(dirname "$0")/lib/swift-ways.sh"

# The ways to change the photo library, a row each, as way() in
# lib/swift-ways.sh takes it.
ways='
  BEGIN {
    way("a block of changes", "", "^performChanges(AndWait)?$", "")
    way("a change request", "", "^PH[A-Za-z]*(Change|Creation)Request$", "")
    way("an edit", "", "^PHContentEditingOutput$", "")
    way("saving to the library", "", "^(UIImageWriteToSavedPhotosAlbum|UISaveVideoAtPathToSavedPhotosAlbum)$", "")
  }
'

check_swift_ways --debug-code-passes "$ways" \
  'The app changes nothing in the photo library (CLAUDE.md, Conventions).' "$@"
