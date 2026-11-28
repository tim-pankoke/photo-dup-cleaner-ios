#!/usr/bin/env bash
# Fails unless the selected Xcode is the version .xcode-version pins, so that
# a check green on one machine is green on the next and in CI, which selects
# that version by the same file.
set -euo pipefail

pinned=$(tr -d '[:space:]' <"$(dirname "$0")/../../.xcode-version")
# xcodebuild -version prints "Xcode 27.2" on its first line.
selected=$(xcodebuild -version | awk 'NR == 1 { print $2 }')
if [ "$selected" != "$pinned" ]; then
  echo "This repo builds with Xcode $pinned (.xcode-version), but Xcode $selected is selected." >&2
  echo "Select it with: sudo xcode-select -s /Applications/Xcode_$pinned.app" >&2
  exit 1
fi
