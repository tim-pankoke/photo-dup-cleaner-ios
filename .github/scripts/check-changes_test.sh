#!/usr/bin/env bash
# Tests check-changes.sh on trees of Swift code written here, on a repo of
# its own, and on this repo itself. It reads Swift code through
# lib/swift-ways.sh, as check-no-network.sh does, whose test covers comments
# and strings, and hidden and missing directories. make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"
source "$here/lib/swift-ways-testing.sh" "$here/check-changes.sh"

favorite=$'try await PHPhotoLibrary.shared().performChanges {\n  PHAssetChangeRequest(for: asset).isFavorite = true\n}'
# scanned_in <file>: the check on a tree of that one file, which holds the
# deletion that the PhotoKit adapter makes ($deletion).
scanned_in() { tree "$1" "$deletion" && scanned; }
tree Sources/Keeper.swift $'import Photos\n\n'"$favorite"
check "a block of changes to the library fails" fails scanned
check "the failure names the file, the line and what it found" \
  said "$tmp/tree/Sources/Keeper.swift:3: a block of changes: performChanges"
check "and the change request in it" said "$tmp/tree/Sources/Keeper.swift:4: a change request: PHAssetChangeRequest"
check "and the rule it breaks" \
  said 'The app changes nothing in the photo library but the one deletion request in the PhotoKit adapter (CLAUDE.md, Conventions).'

check "so does the block that waits" \
  finds 'try PHPhotoLibrary.shared().performChangesAndWait { remove() }' 'a block of changes: performChangesAndWait'
check "and adding an asset" \
  finds 'let request = PHAssetCreationRequest.forAsset()' 'a change request: PHAssetCreationRequest'
check "and changing an album" \
  finds 'PHAssetCollectionChangeRequest(for: album)?.addAssets(assets)' 'a change request: PHAssetCollectionChangeRequest'
check "and a folder of albums" \
  finds 'PHCollectionListChangeRequest.deleteCollectionLists(folders)' 'a change request: PHCollectionListChangeRequest'
check "and an edit's output" \
  finds 'let output = PHContentEditingOutput(contentEditingInput: input)' 'an edit: PHContentEditingOutput'
check "and saving an image to the library through UIKit" \
  finds 'UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)' 'saving to the library: UIImageWriteToSavedPhotosAlbum'
check "and a video" \
  finds 'UISaveVideoAtPathToSavedPhotosAlbum(path, nil, nil, nil)' 'saving to the library: UISaveVideoAtPathToSavedPhotosAlbum'

check "reading the library passes" \
  ignores $'import Photos\n\nlet assets = PHAsset.fetchAssets(with: .image, options: nil)\nlet access = await PHPhotoLibrary.requestAuthorization(for: .readWrite)'
check "and so does loading an image" \
  ignores 'PHImageManager.default().requestImage(for: asset, targetSize: size, contentMode: .aspectFit, options: nil) { _, _ in }'
check "and an edit's input, which reads one" \
  ignores 'asset.requestContentEditingInput(with: nil) { input, _ in show(input?.adjustmentData) }'
check "and writing a resource's data to a file, which reads the library" \
  ignores 'try await PHAssetResourceManager.default().writeData(for: resource, toFile: url, options: nil)'
check "and checking that a video could be saved, which saves nothing" \
  ignores 'let savable = UIVideoAtPathIsCompatibleWithSavedPhotosAlbum(path)'
check "a mention in a comment does not count" ignores '/// Changes nothing: no performChanges, no PHAssetChangeRequest.'

# Builds for the simulator alone may change the library, the simulator's own,
# as the Readout adds the Seed to it. The User's iPhone runs a debug build
# (docs/setup.md, Building to the iPhone), so code of debug builds alone may
# not.
fails_at() { finds "$1" 'a block of changes: performChanges' "$2"; }
simulator() { printf '#if targetEnvironment(simulator)\n%s\n#endif' "$1"; }
check "a change in code of debug builds alone fails, as the User's iPhone runs one" \
  fails_at $'#if DEBUG\n'"$favorite"$'\n#endif' 2
check "a change in code of builds for the simulator alone passes" ignores "$(simulator "$favorite")"
check "also of debug builds for the simulator alone, as the Readout's" \
  ignores $'#if DEBUG && targetEnvironment(simulator)\n'"$favorite"$'\n#endif'
check "also with the conditions the other way round" \
  ignores $'#if targetEnvironment(simulator) && DEBUG\n'"$favorite"$'\n#endif'
check "but one where either holds fails" \
  fails_at $'#if DEBUG || targetEnvironment(simulator)\n'"$favorite"$'\n#endif' 2
check "and one of debug builds for a device" \
  fails_at $'#if DEBUG && !targetEnvironment(simulator)\n'"$favorite"$'\n#endif' 2
check "and one in parentheses, which the check reads no further" \
  fails_at $'#if (DEBUG && targetEnvironment(simulator))\n'"$favorite"$'\n#endif' 2
check "also with a comment after the condition" \
  ignores $'#if targetEnvironment(simulator)  // The Seed.\n'"$favorite"$'\n#endif'
check "also indented" ignores $'  #if targetEnvironment(simulator)\n    '"$favorite"$'\n  #endif'
check "and within another condition there" ignores "$(simulator $'#if os(iOS)\n'"$favorite"$'\n#endif')"
check "and within one of debug builds there" ignores "$(simulator "$(printf '#if DEBUG\n%s\n#endif' "$favorite")")"
check "but one after its #endif fails" fails_at "$(simulator 'let seed = 1')"$'\n'"$favorite" 4
check "and one after another condition within it, in code of builds for the simulator alone, passes" \
  ignores "$(simulator $'#if os(iOS)\nlet x = 1\n#endif\n'"$favorite")"
check "one in the #else of #if targetEnvironment(simulator) fails" \
  fails_at $'#if targetEnvironment(simulator)\nlet x = 1\n#else\n'"$favorite"$'\n#endif' 4
check "and one in #if !targetEnvironment(simulator)" \
  fails_at $'#if !targetEnvironment(simulator)\n'"$favorite"$'\n#endif' 2
check "but one in its #else passes" \
  ignores $'#if !targetEnvironment(simulator)\nlet x = 1\n#else\n'"$favorite"$'\n#endif'
check "one in #elseif targetEnvironment(simulator) passes" \
  ignores $'#if os(macOS)\nlet x = 1\n#elseif targetEnvironment(simulator)\n'"$favorite"$'\n#endif'
check "but not in the #else after it" \
  fails_at $'#if os(macOS)\nlet x = 1\n#elseif targetEnvironment(simulator)\nlet y = 1\n#else\n'"$favorite"$'\n#endif' 6
check "#if targetEnvironment(simulator) in a comment counts for nothing" \
  fails_at $'// #if targetEnvironment(simulator)\n'"$favorite" 2
check "nor in a block comment" fails_at $'/*\n#if targetEnvironment(simulator)\n*/\n'"$favorite" 4
check "nor in a string over several lines" \
  fails_at $'let text = """\n#if targetEnvironment(simulator)\n"""\n'"$favorite" 4
check "each file starts outside code of builds for the simulator alone" \
  bash -c 'mkdir -p "$1/tree/Sources" && printf "#if targetEnvironment(simulator)\nlet x = 1\n" >"$1/tree/Sources/A.swift" &&
    printf "%s\n" "$2" >"$1/tree/Sources/B.swift" && ! bash "$3" "$1/tree" 2>/dev/null' \
  _ "$tmp/files" "$favorite" "$here/check-changes.sh"

# The one deletion request in the PhotoKit adapter passes (spec 0002,
# Deletion): its block of changes, and the request in it to delete the
# Photos. Every other change fails, in the adapter too.
adapter=App/PhotoDupCleaner/PhotoKitLibrary.swift
deletion=$'try await PHPhotoLibrary.shared().performChanges { @Sendable in\n  PHAssetChangeRequest.deleteAssets(assets as NSArray)\n}'
in_the_adapter() { tree "$adapter" "$1" && scanned; }
check "the one deletion request in the PhotoKit adapter passes" in_the_adapter "$deletion"
check "also with the code around it" \
  in_the_adapter $'import Photos\n\nfunc delete() async throws {\n  '"$deletion"$'\n}'
check "the same deletion in another file fails" fails scanned_in App/PhotoDupCleaner/Delete.swift
check "and names its block of changes" \
  said "$tmp/tree/App/PhotoDupCleaner/Delete.swift:1: a block of changes: performChanges"
check "and its request" \
  said "$tmp/tree/App/PhotoDupCleaner/Delete.swift:2: a change request: PHAssetChangeRequest"
check "and in a file of the adapter's name in another directory" \
  fails scanned_in Core/Sources/PhotoKitLibrary.swift
check "a second deletion in the adapter fails" fails in_the_adapter "$deletion"$'\n'"$deletion"
check "and names its block of changes" said "$tmp/tree/$adapter:4: a block of changes: performChanges"
check "and its request" said "$tmp/tree/$adapter:5: a change request: PHAssetChangeRequest"
check "but not the first" fails grep -qE ':[12]: ' "$tmp/stderr"
check "another change in the adapter's block fails" \
  fails in_the_adapter $'try await PHPhotoLibrary.shared().performChanges {\n  PHAssetChangeRequest(for: asset).isFavorite = true\n}'
check "and names it" said "$tmp/tree/$adapter:2: a change request: PHAssetChangeRequest"
check "and so does a deletion of albums there" \
  fails in_the_adapter $'try await PHPhotoLibrary.shared().performChanges {\n  PHAssetCollectionChangeRequest.deleteAssetCollections(albums)\n}'
check "and a deletion in a block of changes that waits" \
  fails in_the_adapter $'try PHPhotoLibrary.shared().performChangesAndWait {\n  PHAssetChangeRequest.deleteAssets(assets as NSArray)\n}'
check "and names the block" \
  said "$tmp/tree/$adapter:1: a block of changes: performChangesAndWait"
check "a deletion in the adapter's comment does not use up its one" \
  fails in_the_adapter "// performChanges { PHAssetChangeRequest.deleteAssets(assets) }"$'\n'"$deletion"$'\n'"$deletion"
check "and the check names the second deletion" said "$tmp/tree/$adapter:5: a block of changes"

tree README.md 'The app uses no performChanges.'
check "a tree without Swift code passes" scanned
check "and says nothing" test ! -s "$tmp/stderr"

# A change in each of App/ and Core/, and one beside them.
check "without a directory, it checks App/ and Core/ of its repo, from anywhere" \
  fails in_a_repo_of_its_own App/PhotoDupCleaner/Delete.swift 'PHAssetChangeRequest.deleteAssets(assets)' \
  Core/Sources/Save.swift 'UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)' \
  Tools/Seed.swift 'PHAssetCreationRequest.forAsset()'
check "it names the file in App/, by its path in the repo" \
  grep -qxF 'App/PhotoDupCleaner/Delete.swift:1: a change request: PHAssetChangeRequest' "$tmp/stderr"
check "and the one in Core/" \
  said "Core/Sources/Save.swift:1: saving to the library: UIImageWriteToSavedPhotosAlbum"
check "and only them" fails said Tools/Seed.swift

check "the repo itself passes" bash "$here/check-changes.sh"
check "make check runs it" \
  grep -qxF 'bash .github/scripts/check-changes.sh' <(make --no-print-directory -n -C "$here/../.." check)
check "and so does make check-changes, as the check on changes is named" \
  grep -qxF 'bash .github/scripts/check-changes.sh' \
  <(make --no-print-directory -n -C "$here/../.." check-changes)

# The failure points to CLAUDE.md's Conventions for the rule.
conventions=$(section "$here/../../CLAUDE.md" '## Conventions')
check "CLAUDE.md's Conventions state the rule" \
  grep -qF 'The app changes nothing in the photo library but deleting the Photos the User confirmed' \
  <<<"$conventions"
check "and that the one deletion request is the PhotoKit adapter's" \
  grep -qF 'the one deletion request in the PhotoKit adapter' <<<"$conventions"
check "and name the check" grep -qF '.github/scripts/check-changes.sh' <<<"$conventions"
check "and say that it knows only the ways its table lists" \
  grep -qF 'It knows only the ways that its table lists' <<<"$(grep -F 'check-changes.sh' <<<"$conventions")"

finish
