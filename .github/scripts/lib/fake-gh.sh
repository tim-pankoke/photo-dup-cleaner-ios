# shellcheck shell=bash
# Sourced after testing.sh by the tests of the scripts that comment on a PR.
# It puts a fake `gh api` first on PATH, which posts, updates and deletes the
# PR's comments in $tmp/gh/comments.json, oldest first, for the REPO and PR the
# test exports, and gives the test helpers that read the first comment. Like
# `gh` on GitHub's Linux runners, it can't be started with an argument of
# 128 KiB or more, which macOS would allow.

mkdir "$tmp/gh"
echo '[]' >"$tmp/gh/comments.json"
cat >"$tmp/bin/gh" <<'FAKE'
#!/usr/bin/env bash
set -euo pipefail
db=$FAKE_GH/comments.json
# Linux's execve refuses an argument this long with its terminating NUL
# (MAX_ARG_STRLEN), and the shell then exits 126.
LC_ALL=C
for arg; do
  [ ${#arg} -lt 131072 ] || { echo "fake gh: Argument list too long" >&2; exit 126; }
done
[ "$1" = api ] || { echo "fake gh: unsupported command: $*" >&2; exit 1; }
shift
method=GET path=''
# The body goes through a file, since jq can't take it as an argument either.
body=$FAKE_GH/body
: >"$body"
while [ $# -gt 0 ]; do
  case $1 in
    --paginate) ;;
    --method) method=$2; shift ;;
    -F)
      [ "$2" = body=@- ] || { echo "fake gh: unsupported field: $2" >&2; exit 1; }
      cat >"$body"
      shift ;;
    *) path=$1 ;;
  esac
  shift
done
case "$method $path" in
  "GET repos/$REPO/issues/$PR/comments") cat "$db" ;;
  "POST repos/$REPO/issues/$PR/comments")
    jq --rawfile body "$body" '. + [{id: ((map(.id) | max // 99) + 1), body: $body}]' "$db" >"$db.new" ;;
  "PATCH repos/$REPO/issues/comments/"*)
    jq --argjson id "${path##*/}" --rawfile body "$body" \
      'if any(.id == $id) then map(if .id == $id then .body = $body else . end) else error("no comment \($id)") end' \
      "$db" >"$db.new" ;;
  "DELETE repos/$REPO/issues/comments/"*)
    jq --argjson id "${path##*/}" \
      'if any(.id == $id) then map(select(.id != $id)) else error("no comment \($id)") end' \
      "$db" >"$db.new" ;;
  *) echo "fake gh: unexpected $method $path" >&2; exit 1 ;;
esac
[ ! -f "$db.new" ] || mv "$db.new" "$db"
FAKE
chmod +x "$tmp/bin/gh"
export FAKE_GH="$tmp/gh"

comment_count() { jq length "$tmp/gh/comments.json"; }
comment() { jq -r '.[0].body' "$tmp/gh/comments.json"; }
comment_has() { grep -qF -- "$1" <<<"$(comment)"; }
comment_lacks() { ! comment_has "$1"; }
