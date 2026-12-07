# shellcheck shell=bash
# Sourced by the *_test.sh in .github/scripts/. It makes the temporary directory
# $tmp, removed on exit, and puts $tmp/bin first on PATH for fake commands. A
# test reports with `check` and ends with `finish`.

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/bin"
export PATH="$tmp/bin:$PATH"

failures=0
# check <description> <command...> reports whether the command succeeds.
check() {
  local what=$1
  shift
  if "$@"; then echo "ok   $what"; else echo "FAIL $what" >&2; failures=$((failures + 1)); fi
}

# fails <command...> succeeds when the command fails, for `check`.
fails() { ! "$@"; }

# said <text> tells whether the stderr the test saved to $tmp/stderr holds text.
said() { grep -qF "$1" "$tmp/stderr"; }

# printed <text> tells whether the stdout the test saved to $tmp/stdout holds text.
printed() { grep -qF -- "$1" "$tmp/stdout"; }

# block <file> <line> prints the file's line that is exactly <line>, such as
# 'on:' or '  deploy:' in a workflow, and the lines below it that are indented
# deeper, without blank lines. It reads YAML only as far as indentation goes,
# for the tests that check what a workflow runs.
block() {
  awk -v head="$2" '
    $0 == head { print; inside = 1; indent = match(head, /[^ ]/); next }
    !inside || /^[[:space:]]*$/ { next }
    match($0, /[^ ]/) <= indent { exit }
    { print }
  ' "$1"
}

# section <file> <heading> prints the Markdown file's section under the line
# that is exactly <heading>, such as '## Conventions' in CLAUDE.md: the heading
# and the lines below it, up to the next heading of its level or higher.
section() {
  awk -v head="$2" '
    function level(line) { return match(line, /[^#]/) - 1 }
    $0 == head { print; inside = 1; next }
    inside && /^#+ / && level($0) <= level(head) { exit }
    inside
  ' "$1"
}

# runs <job> prints each command that a workflow's job, as `block` prints it,
# runs, one line each.
runs() { grep -E '^ +(- )?run:' <<<"$1" | sed -E 's/^ +(- )?run: *//'; }

# actions <job> prints the Actions that a workflow's job, as `block` prints it,
# uses, by name without the version, each followed by a space.
actions() { grep -oE 'uses: [^@]+' <<<"$1" | sed 's/uses: //' | tr '\n' ' '; }

# downloads <job> prints, for each step of a workflow's job, as `block` prints
# it, that uses actions/download-artifact, where that step puts the artifact:
# the path it names, or "the checkout", download-artifact's default, where it
# names none.
downloads() {
  awk '
    function report() { if (fetching) print (path == "" ? "the checkout" : path); fetching = 0; path = "" }
    /^ *- / { report() }
    /uses: actions\/download-artifact@/ { fetching = 1 }
    fetching && /^ +path: / { sub(/^ +path: /, ""); path = $0 }
    END { report() }
  ' <<<"$1"
}

# app_settings <dir> <configuration> prints the app target's build settings, as
# JSON, that xcodebuild reports for the Xcode project in <dir>/App, built for an
# iPhone in that configuration, or nothing where it reports no app.
app_settings() {
  xcodebuild -project "$1/App/PhotoDupCleaner.xcodeproj" -scheme PhotoDupCleaner \
    -derivedDataPath "$tmp/DerivedData" -destination 'generic/platform=iOS' -configuration "$2" \
    -showBuildSettings -json 2>"$tmp/stderr" |
    jq '.[] | select(.target == "PhotoDupCleaner") | .buildSettings'
}

# setting <settings> <name> prints the value of one of the build settings, as
# `app_settings` prints them, or nothing.
setting() { jq -r --arg name "$2" '.[$name] // ""' <<<"$1"; }

# info_plist <settings> prints the path of the Info.plist file that the build
# settings, as `app_settings` prints them, name, or nothing where they name
# none.
info_plist() {
  local file
  file=$(setting "$1" INFOPLIST_FILE)
  if [ -n "$file" ]; then echo "$(setting "$1" SRCROOT)/$file"; fi
}

# plist_value <plist> <key> [<format>] prints the value of one of the plist's
# keys as text, or in the format given, such as json for an array, or nothing
# where the plist or the key is missing.
plist_value() { plutil -extract "$2" "${3:-raw}" -o - "$1" 2>/dev/null || true; }

# compiles_assets <assets> <iOS> [<option>...] compiles the asset catalog or
# Icon Composer document for an iPhone with that iOS or later, as the build
# does, with the options of actool given, such as `--app-icon AppIcon`, into
# $tmp/compiled, with the compiler's report in $tmp/report.plist and the keys
# it adds to the app's Info.plist in $tmp/assets.plist. The build fails on the
# warnings of Swift and C alone, not on those of the asset catalog's compiler,
# so a test compiles the assets by themselves to see them.
compiles_assets() {
  local assets=$1 ios=$2
  shift 2
  rm -rf "$tmp/compiled"
  mkdir "$tmp/compiled"
  xcrun actool "$assets" --compile "$tmp/compiled" "$@" \
    --platform iphoneos --target-device iphone --minimum-deployment-target "$ios" \
    --output-partial-info-plist "$tmp/assets.plist" --output-format xml1 \
    --errors --warnings --notices >"$tmp/report.plist" 2>"$tmp/stderr"
}

# remarks prints the errors, warnings and notices of the report that
# `compiles_assets` saved: all it holds besides the files compiled.
remarks() {
  plutil -convert json -o - "$tmp/report.plist" |
    jq -c 'del(.["com.apple.actool.compilation-results"]) | to_entries[]'
}

# finish fails the test when any check failed.
finish() {
  if [ "$failures" -gt 0 ]; then
    echo "$failures check(s) failed" >&2
    exit 1
  fi
}
