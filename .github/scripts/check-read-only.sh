#!/usr/bin/env bash
# check-read-only.sh [<dir>...] is the check on changes: it fails when the
# Swift code in the directories, by default App/ and Core/ of this repo, uses
# a way to change the photo library outside code that only builds for the
# simulator compile, but for the one deletion request in the PhotoKit adapter
# (App/PhotoDupCleaner/PhotoKitLibrary.swift), which deletes the Photos the
# User confirmed: the app changes nothing else in the library, and the rule
# is in CLAUDE.md, Conventions. Builds for the simulator may change the
# simulator's own library, as the Readout adds the Seed to it
# (App/PhotoDupCleaner/Seed.swift). Debug builds may not, as the User's
# iPhone runs one. make check runs it.
#
# The ways are the rows of the table below: PhotoKit's block of changes, in
# which it makes every change to the library, the requests made in it, and
# UIKit's functions that save to the library. It looks for them outside
# comments and outside the code of builds for the simulator, as
# lib/swift-ways.sh says which that is, and names each one it finds as
# <file>:<line>: <way>: <what it found>. It knows no other way, such as a
# share sheet, in which the User saves a Photo and the app none. A new way
# gets a row in the table and a test in check-read-only_test.sh; CLAUDE.md
# points to the table and lists no way.
#
# The adapter's deletion passes as the two rows of exempt() below: in that
# file alone, its first block of changes, with no wait, and its first request
# to delete assets. A second of either fails, and so does every other change
# in that block, or a deletion anywhere else, and a file of the adapter's
# name in another directory.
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
    exempt("App/PhotoDupCleaner/PhotoKitLibrary.swift", "a block of changes", "^performChanges([^A-Za-z0-9_]|$)", 1)
    exempt("App/PhotoDupCleaner/PhotoKitLibrary.swift", "a change request", "^PHAssetChangeRequest[ \t]*\\.[ \t]*deleteAssets[ \t]*\\(", 1)
  }
'

check_swift_ways --simulator-code-passes "$ways" \
  'The app changes nothing in the photo library but the one deletion request in the PhotoKit adapter (CLAUDE.md, Conventions).' "$@"
