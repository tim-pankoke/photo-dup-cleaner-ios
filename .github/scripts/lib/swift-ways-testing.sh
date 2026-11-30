# shellcheck shell=bash
# Sourced after testing.sh, with the path of the check under test as its
# argument, by the tests of the checks that read Swift code through
# lib/swift-ways.sh: check-no-network_test.sh and check-read-only_test.sh. It
# gives them the helpers that run the check on Swift code they write.

swift_ways_check=$1

# tree <file> <code>: a fresh tree in $tmp/tree that holds one file, at the
# path <file> below it, with <code> as its text.
tree() {
  rm -rf "$tmp/tree"
  mkdir -p "$(dirname "$tmp/tree/$1")"
  printf '%s\n' "$2" >"$tmp/tree/$1"
}

# scanned [<dir>...]: the check on the directories, $tmp/tree when none is
# given, with its stderr in $tmp/stderr.
scanned() { bash "$swift_ways_check" "${@:-$tmp/tree}" 2>"$tmp/stderr"; }

# finds <code> <finding> [<line>]: the check fails on a file that holds the
# code, and names the finding at the line, its first by default.
finds() {
  tree Sources/Code.swift "$1"
  fails scanned && said "$tmp/tree/Sources/Code.swift:${3:-1}: $2"
}

# ignores <code>: the check passes on a file that holds the code.
ignores() {
  tree Sources/Code.swift "$1"
  scanned
}

# in_a_repo_of_its_own <file> <code> [<file> <code>...]: the check without a
# directory, run from $tmp, in a repo of its own in $tmp/repo, which holds the
# check, and the library it sources, where this repo does, and each file at
# its path in the repo with its code; with its stderr in $tmp/stderr.
in_a_repo_of_its_own() {
  local repo=$tmp/repo
  rm -rf "$repo"
  mkdir -p "$repo/.github/scripts/lib"
  cp "$swift_ways_check" "$repo/.github/scripts/"
  cp "$(dirname "$swift_ways_check")/lib/swift-ways.sh" "$repo/.github/scripts/lib/"
  while [ $# -gt 0 ]; do
    mkdir -p "$(dirname "$repo/$1")"
    printf '%s\n' "$2" >"$repo/$1"
    shift 2
  done
  (cd "$tmp" && bash "$repo/.github/scripts/$(basename "$swift_ways_check")" 2>"$tmp/stderr")
}
