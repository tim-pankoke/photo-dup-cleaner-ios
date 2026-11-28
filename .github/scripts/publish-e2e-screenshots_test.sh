#!/usr/bin/env bash
# Tests publish-e2e-screenshots.sh against a local bare repo as the remote and a
# fake `gh api` that keeps the PR's comments in a JSON file (lib/fake-gh.sh).
# make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"
source "$here/lib/fake-gh.sh"

git init -q --bare "$tmp/remote.git"
export SCREENSHOTS_REMOTE="$tmp/remote.git"
export REPO=example-owner/example-repo PR=7

files_on_branch() { git --git-dir="$tmp/remote.git" ls-tree -r --name-only screenshots | tr '\n' ' '; }
shots() { # shots <name...>: a fresh make e2e output folder with these PNGs
  rm -rf "$tmp/shots"
  mkdir "$tmp/shots"
  for name in "$@"; do printf 'png %s %s\n' "$name" "$SHA" >"$tmp/shots/$name.png"; done
}
publish() { bash "$here/publish-e2e-screenshots.sh" "$tmp/shots" >/dev/null; }

# The first run creates the screenshots branch and the comment.
SHA=1111111aaaaaaaa E2E_RESULT=success
export SHA E2E_RESULT
shots 01-home-dark 01-home-light
publish
check "the first run creates the branch with the PR folder" \
  test "$(files_on_branch)" = "e2e/pr-7/01-home-dark.png e2e/pr-7/01-home-light.png "
check "the bot commits with a Conventional Commit subject" \
  test "$(git --git-dir="$tmp/remote.git" log -1 --format=%s screenshots)" = "chore(screenshots): e2e of PR #7 at 1111111"
check "the first run posts one comment" test "$(comment_count)" = 1
check "the comment carries the marker that later runs find it by" \
  test "$(comment | head -n1)" = "<!-- e2e-screenshots -->"
check "the comment shows each screenshot inline from the screenshots branch" \
  comment_has '<img src="https://github.com/example-owner/example-repo/raw/screenshots/e2e/pr-7/01-home-light.png?v=1111111"'
check "each inline screenshot links to its file page" \
  comment_has '<a href="https://github.com/example-owner/example-repo/blob/screenshots/e2e/pr-7/01-home-light.png"><img '
check "the comment names each screenshot as a link to its file page, for the GitHub app" \
  comment_has 'Open one: [01-home-dark](https://github.com/example-owner/example-repo/blob/screenshots/e2e/pr-7/01-home-dark.png) · [01-home-light](https://github.com/example-owner/example-repo/blob/screenshots/e2e/pr-7/01-home-light.png)'
check "the comment names the commit" comment_has 1111111

# A rerun with the same screenshots has nothing to commit.
publish
check "a rerun with the same screenshots adds no commit" \
  test "$(git --git-dir="$tmp/remote.git" rev-list --count screenshots)" = 1
check "a rerun still keeps one comment" test "$(comment_count)" = 1

# Someone else's folder on the branch, such as the ship workflow's verify shots.
git clone -q "$tmp/remote.git" --branch screenshots "$tmp/other"
mkdir -p "$tmp/other/verify/ticket-9"
echo png >"$tmp/other/verify/ticket-9/01-a.png"
git -C "$tmp/other" add -A
git -C "$tmp/other" -c user.name=Other -c user.email=other@example.invalid -c commit.gpgsign=false commit -qm other
git -C "$tmp/other" push -q origin screenshots

# A later push replaces the PR folder and updates the same comment.
SHA=2222222bbbbbbbb
shots 01-home-dark 02-scan-dark
publish
check "a later run replaces the PR folder and keeps other folders" \
  test "$(files_on_branch)" = "e2e/pr-7/01-home-dark.png e2e/pr-7/02-scan-dark.png verify/ticket-9/01-a.png "
check "a later run pushes the new images" \
  test "$(git --git-dir="$tmp/remote.git" show screenshots:e2e/pr-7/01-home-dark.png)" = "png 01-home-dark 2222222bbbbbbbb"
check "a later run updates the comment instead of posting another" test "$(comment_count)" = 1
check "the updated comment shows the new screenshots" \
  comment_has 'e2e/pr-7/02-scan-dark.png?v=2222222'
check "the updated comment drops the old screenshots" comment_lacks 01-home-light

# A push that loses a race to another run tries again.
cat >"$tmp/remote.git/hooks/pre-receive" <<HOOK
#!/bin/sh
[ -e "$tmp/lost-once" ] && exit 0
touch "$tmp/lost-once"
echo "rejected once, as if another run had pushed first" >&2
exit 1
HOOK
chmod +x "$tmp/remote.git/hooks/pre-receive"
SHA=5555555eeeeeeee
shots 02-scan-light
publish 2>/dev/null
check "a push that lost a race is retried" \
  test "$(files_on_branch)" = "e2e/pr-7/02-scan-light.png verify/ticket-9/01-a.png "
rm "$tmp/remote.git/hooks/pre-receive"

# A failed run that took no screenshots says so and shows none.
SHA=3333333cccccccc E2E_RESULT=failure
shots
publish
check "a failed run without screenshots empties the PR folder" \
  test "$(files_on_branch)" = "verify/ticket-9/01-a.png "
check "a failed run says that make e2e failed" comment_has 'make e2e` failed'
check "a failed run shows no images" comment_lacks '<img'
check "a failed run without screenshots offers none to open" comment_lacks 'Open one:'
check "a failed run still updates the one comment" test "$(comment_count)" = 1

# A failed run with screenshots shows the ones it took.
SHA=4444444dddddddd
shots 01-home-dark
publish
check "a failed run shows the screenshots it took" comment_has '01-home-dark.png?v=4444444'
check "a failed run with screenshots still says it failed" comment_has 'make e2e` failed'

# So many screenshots that the comment is longer than an argument to a command
# may be on GitHub's runners.
SHA=6666666ffffffff E2E_RESULT=success
shots $(printf 'section-%03d-dark ' $(seq 1 400))
publish
check "the comment of many screenshots is longer than one argument may be" \
  test "$(comment | wc -c)" -gt 131072
check "the comment of many screenshots shows the last one" \
  comment_has 'e2e/pr-7/section-400-dark.png?v=6666666'

# The screenshot comments are the PR's comments that start with the marker.
marker='<!-- e2e-screenshots -->'
screenshot_comments() { jq --arg marker "$marker" 'map(select(.body | startswith($marker)))' "$tmp/gh/comments.json"; }
screenshot_comment_count() { screenshot_comments | jq length; }
# screenshot_comment <n> prints the n-th screenshot comment, counted from 1.
screenshot_comment() { screenshot_comments | jq -r --argjson n "$1" '.[$n - 1].body'; }
longest_screenshot_comment() { screenshot_comments | jq 'map(.body | utf8bytelength) | max'; }
# shown <n> prints the screenshots that the n-th screenshot comment shows, in
# order, one a line; offered <n> those its "Open one:" line links.
shown() { screenshot_comment "$1" | grep -oE '<img [^>]*>' | sed -E 's/.* alt="([^"]*)".*/\1/'; }
offered() { screenshot_comment "$1" | grep '^Open one: ' | grep -oE '\[[^]]*\]' | tr -d '[]'; }

# A comment holds as many screenshots as fit in COMMENT_LIMIT bytes: those that
# fill one to the limit stay in it, and one byte less spreads them over two.
SHA=7777777aaaaaaaa
shots edge-1-dark edge-2-dark edge-3-dark
publish
full=$(longest_screenshot_comment)
COMMENT_LIMIT=$full publish
check "screenshots that fill a comment to the limit stay in one" test "$(screenshot_comment_count)" = 1
check "a single comment doesn't count itself" test "$(screenshot_comment 1 | sed -n 2p)" = '### Screenshots'
COMMENT_LIMIT=$((full - 1)) publish
check "screenshots a byte over the limit spread over two comments" test "$(screenshot_comment_count)" = 2
check "neither comment is longer than the limit" test "$(longest_screenshot_comment)" -le $((full - 1))
check "each comment starts with the marker that later runs find it by" \
  test "$(screenshot_comment 2 | head -n1)" = "$marker"
check "the first comment counts itself as the first of two" \
  test "$(screenshot_comment 1 | sed -n 2p)" = '### Screenshots 1 of 2'
check "the second comment counts itself as the second of two" \
  test "$(screenshot_comment 2 | sed -n 2p)" = '### Screenshots 2 of 2'
check "the first comment shows the first screenshots, as many as fit" \
  test "$(shown 1 | tr '\n' ' ')" = 'edge-1-dark edge-2-dark '
check "the second comment shows the rest" test "$(shown 2)" = edge-3-dark
check "the first comment offers to open the screenshots it shows" \
  test "$(offered 1 | tr '\n' ' ')" = 'edge-1-dark edge-2-dark '
check "the second comment offers to open the screenshot it shows" test "$(offered 2)" = edge-3-dark
check "the second comment links its screenshot to its file page" \
  grep -qF '<a href="https://github.com/example-owner/example-repo/blob/screenshots/e2e/pr-7/edge-3-dark.png"><img ' <<<"$(screenshot_comment 2)"
check "the second comment names the commit too" grep -qF '7777777.' <<<"$(screenshot_comment 2)"

# Someone else comments on the PR after the screenshot comments.
printf 'Looks good.' | gh api --method POST "repos/$REPO/issues/$PR/comments" -F body=@-
earlier=$(screenshot_comments | jq -r 'map(.id) | join(" ")')

# Twice as many screenshots as an e2e run took when one comment no longer
# held them, under names as long as theirs.
SHA=8888888aaaaaaaa
shots $(printf 'duplicate-groups-review-screen-%04d-dark ' $(seq 1 1100))
publish
check "screenshots too many for one comment spread over several" test "$(screenshot_comment_count)" -gt 2
check "a run that needs more comments updates those it posted before" \
  test "$(screenshot_comments | jq -r '.[:2] | map(.id) | join(" ")')" = "$earlier"
check "and posts the others after the comments in between" \
  test "$(jq -r 'map(.body)[2]' "$tmp/gh/comments.json")" = 'Looks good.'
check "no comment is as long as GitHub allows" test "$(longest_screenshot_comment)" -lt 262144
check "the comments show every screenshot once, in order" \
  test "$(for n in $(seq "$(screenshot_comment_count)"); do shown "$n"; done)" = \
  "$(printf 'duplicate-groups-review-screen-%04d-dark\n' $(seq 1 1100))"
check "each comment offers to open the screenshots it shows" \
  test "$(for n in $(seq "$(screenshot_comment_count)"); do offered "$n"; done)" = \
  "$(printf 'duplicate-groups-review-screen-%04d-dark\n' $(seq 1 1100))"
check "the last comment counts itself as the last" \
  test "$(screenshot_comment "$(screenshot_comment_count)" | sed -n 2p)" = \
  "### Screenshots $(screenshot_comment_count) of $(screenshot_comment_count)"

# A later run that needs fewer comments updates the first and deletes the rest.
first=$(screenshot_comments | jq '.[0].id')
SHA=9999999aaaaaaaa
shots 01-home-dark 01-home-light
publish
check "a later run that needs fewer comments deletes the rest" test "$(screenshot_comment_count)" = 1
check "it updates the first comment instead of posting another" test "$(screenshot_comments | jq '.[0].id')" = "$first"
check "the one comment shows the later run's screenshots" \
  test "$(shown 1 | tr '\n' ' ')" = '01-home-dark 01-home-light '
check "the one comment no longer counts itself" test "$(screenshot_comment 1 | sed -n 2p)" = '### Screenshots'
check "the comments of others stay" test "$(jq -r 'map(.body) | index("Looks good.")' "$tmp/gh/comments.json")" = 1

# A screenshot that alone is longer than the limit still gets a comment.
SHA=aaaaaaa11111111
shots edge-1-dark edge-2-dark edge-3-dark
COMMENT_LIMIT=1 publish
check "each screenshot longer than the limit gets a comment of its own" test "$(screenshot_comment_count)" = 3

# A failed run without screenshots says so in one comment, after several.
SHA=bbbbbbb22222222 E2E_RESULT=failure
shots
publish
check "a run without screenshots deletes all comments but one" test "$(screenshot_comment_count)" = 1
check "the one comment says that make e2e took no screenshots" \
  grep -qF '**`make e2e` failed** on bbbbbbb and took no screenshots.' <<<"$(screenshot_comment 1)"
check "the one comment shows no screenshot" fails grep -qF '<img' <<<"$(screenshot_comment 1)"
check "the one comment doesn't count itself" test "$(screenshot_comment 1 | sed -n 2p)" = '### Screenshots'

finish
