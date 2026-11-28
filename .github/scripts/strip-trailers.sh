#!/usr/bin/env bash
# strip-trailers.sh <message file> removes the Co-Authored-By and
# Claude-Session trailers from the commit message in the file, and the blank
# lines they leave at its end (CLAUDE.md, Conventions). The commit-msg hook in
# .githooks/ runs it on each commit's message before git records it.
set -euo pipefail

message=$1
cleaned=$(mktemp)
trap 'rm -f "$cleaned"' EXIT

# A message without those trailers stays as written, byte for byte, blank lines
# at its end included. Git reads a trailer's key in any case.
awk '
  tolower($0) ~ /^(co-authored-by|claude-session):/ { removed = 1; next }
  { line[++n] = $0 }
  END {
    if (removed) while (n > 0 && line[n] ~ /^[ \t]*$/) n--
    for (i = 1; i <= n; i++) print line[i]
  }
' "$message" >"$cleaned"
cat "$cleaned" >"$message"
