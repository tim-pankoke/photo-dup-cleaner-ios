#!/usr/bin/env bash
# Tests strip-trailers.sh on commit messages written here. install-hooks_test.sh
# commits through it. make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"

# strips <message> <expected>: strip-trailers.sh leaves the file that holds the
# message holding exactly the expected message.
strips() {
  printf '%s' "$1" >"$tmp/message"
  printf '%s' "$2" >"$tmp/expected"
  bash "$here/strip-trailers.sh" "$tmp/message" && cmp -s "$tmp/message" "$tmp/expected"
}

check "both trailers at the end go, with the blank line before them" strips \
  $'feat: a page\n\nWhy it changed.\n\nCo-Authored-By: An Agent <agent@example.com>\nClaude-Session: https://example.com/session\n' \
  $'feat: a page\n\nWhy it changed.\n'
check "a subject with only those trailers below it stays alone" strips \
  $'feat: a page\n\nCo-Authored-By: An Agent <agent@example.com>\nClaude-Session: https://example.com/session\n' \
  $'feat: a page\n'
check "other trailers beside them stay" strips \
  $'fix: a link\n\nCloses #1\nCo-Authored-By: An Agent <agent@example.com>\nClaude-Session: https://example.com/session\n' \
  $'fix: a link\n\nCloses #1\n'
check "their keys go in any case, as git reads them" strips \
  $'feat: a page\n\nCo-authored-by: An Agent <agent@example.com>\nCLAUDE-SESSION: https://example.com/session\n' \
  $'feat: a page\n'

unchanged=$'fix: a link\n\nA line that names Co-Authored-By: in its middle.\n\nCloses #1\nSigned-off-by: A Person <person@example.com>\n'
check "a message without them stays as written, its body and other trailers included" \
  strips "$unchanged" "$unchanged"
check "so do the blank lines at its end, which git trims itself unless told not to" \
  strips $'docs: a note\n\n\n' $'docs: a note\n\n\n'

finish
