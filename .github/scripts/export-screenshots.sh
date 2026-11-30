#!/usr/bin/env bash
# Exports the screenshots the UI tests kept in a result bundle, each as
# <dir>/<name>.png under the name the test gave it (screenshot(_:) in
# App/PhotoDupCleanerUITests/Screenshot.swift). make e2e runs it.
#
# Usage: export-screenshots.sh <result bundle> <dir>
# Needs: xcrun (Xcode) and jq.
set -euo pipefail

bundle=$1
dir=$2
mkdir -p "$dir"
# A run that failed before its first test leaves no result bundle.
[ -e "$bundle" ] || { echo "no result bundle at $bundle: no screenshots"; exit 0; }

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
xcrun xcresulttool export attachments --path "$bundle" --output-path "$work" >/dev/null

# xcresulttool names each file by a UUID, and lists it in manifest.json, per
# test, with a suggested name: the attachment's name, then _<n>_<UUID>, then
# the extension. make e2e runs a failed test once more, and each attempt keeps
# its own screenshots under the same names, numbered by repetitionNumber. Only
# a test's last attempt counts: the one whose result the test has.
count=0
while IFS=$'\t' read -r file name; do
  # A name is a file name, never a path.
  [[ $name =~ ^[A-Za-z0-9._-]+$ ]] || { echo "screenshot name '$name' may hold only letters, digits, dots, dashes and underscores" >&2; exit 1; }
  [ ! -e "$dir/$name.png" ] || { echo "two screenshots are named '$name'" >&2; exit 1; }
  cp "$work/$file" "$dir/$name.png"
  count=$((count + 1))
done < <(jq -r '
  .[].attachments
  | ([.[].repetitionNumber // 1] | max) as $last
  | .[] | select((.repetitionNumber // 1) == $last and (.exportedFileName | endswith(".png")))
  | [.exportedFileName, (.suggestedHumanReadableName | sub("_[0-9]+_[0-9A-Fa-f-]{36}\\.png$"; ""))]
  | @tsv' "$work/manifest.json")
echo "exported $count screenshot(s) to $dir"
