#!/usr/bin/env bash
# Tests check-read-only.sh on trees of Swift code written here, on a repo of
# its own, and on this repo itself. It reads Swift code through
# lib/swift-ways.sh, as check-no-network.sh does, whose test covers comments
# and strings, and hidden and missing directories. make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"
source "$here/lib/swift-ways-testing.sh" "$here/check-read-only.sh"

favorite=$'try await PHPhotoLibrary.shared().performChanges {\n  PHAssetChangeRequest(for: asset).isFavorite = true\n}'
tree Sources/Keeper.swift $'import Photos\n\n'"$favorite"
check "a block of changes to the library fails" fails scanned
check "the failure names the file, the line and what it found" \
  said "$tmp/tree/Sources/Keeper.swift:3: a block of changes: performChanges"
check "and the change request in it" said "$tmp/tree/Sources/Keeper.swift:4: a change request: PHAssetChangeRequest"
check "and the rule it breaks" said 'The app changes nothing in the photo library (CLAUDE.md, Conventions).'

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

# Debug builds alone may change the library, as the Readout adds the Seed.
debug() { printf '#if DEBUG\n%s\n#endif' "$1"; }
check "a change in code of debug builds alone passes" ignores "$(debug "$favorite")"
check "also with a comment after the condition" ignores $'#if DEBUG  // The Seed.\n'"$favorite"$'\n#endif'
check "also indented" ignores $'  #if DEBUG\n    '"$favorite"$'\n  #endif'
check "and within another condition there" \
  ignores "$(debug $'#if os(iOS)\n'"$favorite"$'\n#endif')"
check "but one after its #endif fails" \
  finds "$(debug 'let seed = 1')"$'\n'"$favorite" 'a block of changes: performChanges' 4
check "and one after another condition within it, in code of debug builds alone, passes" \
  ignores "$(debug $'#if os(iOS)\nlet x = 1\n#endif\n'"$favorite")"
check "one in the #else of #if DEBUG fails" \
  finds $'#if DEBUG\nlet x = 1\n#else\n'"$favorite"$'\n#endif' 'a block of changes: performChanges' 4
check "and one in #if !DEBUG" \
  finds $'#if !DEBUG\n'"$favorite"$'\n#endif' 'a block of changes: performChanges' 2
check "but one in its #else passes" ignores $'#if !DEBUG\nlet x = 1\n#else\n'"$favorite"$'\n#endif'
check "one in #elseif DEBUG passes" ignores $'#if os(macOS)\nlet x = 1\n#elseif DEBUG\n'"$favorite"$'\n#endif'
check "but not in the #else after it" \
  finds $'#if os(macOS)\nlet x = 1\n#elseif DEBUG\nlet y = 1\n#else\n'"$favorite"$'\n#endif' \
  'a block of changes: performChanges' 6
check "and one in a condition that only holds DEBUG among others fails" \
  finds $'#if DEBUG || targetEnvironment(simulator)\n'"$favorite"$'\n#endif' 'a block of changes: performChanges' 2
check "#if DEBUG in a comment counts for nothing" \
  finds $'// #if DEBUG\n'"$favorite" 'a block of changes: performChanges' 2
check "nor in a block comment" \
  finds $'/*\n#if DEBUG\n*/\n'"$favorite" 'a block of changes: performChanges' 4
check "nor in a string over several lines" \
  finds $'let text = """\n#if DEBUG\n"""\n'"$favorite" 'a block of changes: performChanges' 4
check "each file starts outside debug builds' code" \
  bash -c 'mkdir -p "$1/tree/Sources" && printf "#if DEBUG\nlet x = 1\n" >"$1/tree/Sources/A.swift" &&
    printf "%s\n" "$2" >"$1/tree/Sources/B.swift" && ! bash "$3" "$1/tree" 2>/dev/null' \
  _ "$tmp/files" "$favorite" "$here/check-read-only.sh"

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

check "the repo itself passes" bash "$here/check-read-only.sh"
check "make check runs it" \
  grep -qxF 'bash .github/scripts/check-read-only.sh' <(make --no-print-directory -n -C "$here/../.." check)

# The failure points to CLAUDE.md's Conventions for the rule.
conventions=$(section "$here/../../CLAUDE.md" '## Conventions')
check "CLAUDE.md's Conventions state the rule" \
  grep -qF 'The app changes nothing in the photo library' <<<"$conventions"
check "and name the check" grep -qF '.github/scripts/check-read-only.sh' <<<"$conventions"
check "and say that it knows only the ways its table lists" \
  grep -qF 'It knows only the ways that its table lists' <<<"$(grep -F 'check-read-only.sh' <<<"$conventions")"

finish
