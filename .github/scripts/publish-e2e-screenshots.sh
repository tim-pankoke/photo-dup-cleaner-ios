#!/usr/bin/env bash
# Shows the screenshots of `make e2e` in a pull request. It replaces the PR's
# folder e2e/pr-<PR>/ on the screenshots branch with the PNGs in <dir>, then
# embeds them in PR comments, as many as they need, each headed with its
# number, such as "Screenshots 2 of 3", while one alone doesn't hold them.
# Later runs update those comments and delete the ones they no longer need.
#
# Usage: publish-e2e-screenshots.sh <dir>
# Env:   REPO (owner/name), PR (number), SHA (the PR's head commit),
#        E2E_RESULT (the e2e job's result), GH_TOKEN (for gh and git push),
#        SCREENSHOTS_REMOTE (optional; the tests point it at a local repo),
#        COMMENT_LIMIT (optional; the bytes each comment may hold)
set -euo pipefail

source "$(dirname "$0")/lib/bot-git.sh"
source "$(dirname "$0")/lib/pr-comment.sh"

src=$1
: "${REPO:?}" "${PR:?}" "${SHA:?}" "${E2E_RESULT:?}"
[[ $PR =~ ^[0-9]+$ ]] || { echo "PR must be a pull request number, not '$PR'" >&2; exit 1; }
remote=${SCREENSHOTS_REMOTE:-https://github.com/$REPO.git}
branch=screenshots
folder=e2e/pr-$PR
short=${SHA:0:7}
marker='<!-- e2e-screenshots -->'

shopt -s nullglob
shots=("$src"/*.png)
shopt -u nullglob

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# stage_folder checks out the tip of the screenshots branch into $work/repo, or
# a new branch while there is none, and stages the PNGs in <dir> as the PR folder.
stage_folder() {
  rm -rf "$work/repo"
  check_out_branch "$work/repo" "$remote" "$branch"
  rm -rf "${work:?}/repo/$folder"
  if [ ${#shots[@]} -gt 0 ]; then
    mkdir -p "$work/repo/$folder"
    cp "${shots[@]}" "$work/repo/$folder/"
  fi
  git -C "$work/repo" add -A
}

# Other runs push to the same branch, each into its own folder. A push that
# loses such a race starts over from the new tip.
for attempt in 1 2 3; do
  stage_folder
  # Nothing to push when the branch already holds these screenshots.
  if git -C "$work/repo" diff --cached --quiet; then break; fi
  bot_git -C "$work/repo" commit -q -m "chore(screenshots): e2e of PR #$PR at $short"
  if bot_git -C "$work/repo" push -q "$remote" "HEAD:refs/heads/$branch"; then break; fi
  if [ "$attempt" = 3 ]; then
    echo "could not push to the $branch branch" >&2
    exit 1
  fi
done

if [ "$E2E_RESULT" = success ]; then
  status="\`make e2e\` on the simulator, on $short."
elif [ ${#shots[@]} -gt 0 ]; then
  status="**\`make e2e\` failed** on $short. These are the screenshots it took before failing."
else
  status="**\`make e2e\` failed** on $short and took no screenshots."
fi
# Each image and each name also links to the file's page, which shows it at
# full size.
images=() links=()
for shot in ${shots[@]+"${shots[@]}"}; do
  name=${shot##*/}
  name=${name%.png}
  page="https://github.com/$REPO/blob/$branch/$folder/$name.png"
  # The commit in the query keeps browsers from showing a cached older image.
  images+=("<a href=\"$page\"><img src=\"https://github.com/$REPO/raw/$branch/$folder/$name.png?v=$short\" width=\"260\" alt=\"$name\" title=\"$name\"></a>")
  links+=("[$name]($page)")
done

# Each comment stays within the limit, which leaves room to spare under the
# characters GitHub allows a comment (lib/pr-comment.sh), and the screenshots
# spread over as many comments as they need. In the C locale, ${#…} counts
# bytes, which are never fewer than characters.
limit=${COMMENT_LIMIT:-200000}
LC_ALL=C

# compose <n> <count> <first> <number> sets body to the n-th of <count>
# comments, which shows <number> screenshots from the <first>-th on, counted
# from 0, each as its image and as its name in the line of links.
compose() {
  local heading='### Screenshots' shown='' opener=''
  [ "$2" = 1 ] || heading+=" $1 of $2"
  if [ "$4" -gt 0 ]; then
    printf -v shown '%s ' "${images[@]:$3:$4}"
    printf -v opener ' · %s' "${links[@]:$3:$4}"
    opener="Open one:${opener# ·}"
  fi
  printf -v body '%s\n%s\n\n%s\n\n%s\n\n%s' "$marker" "$heading" "$status" "$shown" "$opener"
}

# spread <count> sets bodies to the comments that show the screenshots, in
# order, each headed as one of <count>. Each comment shows the next
# screenshots, as many as fit within the limit, and at least one.
spread() {
  local count=$1 first=0 fewest most middle
  bodies=()
  while :; do
    # The most screenshots that fit, found by halving the range they lie in.
    fewest=1 most=$((${#images[@]} - first))
    while [ "$fewest" -lt "$most" ]; do
      middle=$(((fewest + most + 1) / 2))
      compose $((${#bodies[@]} + 1)) "$count" "$first" "$middle"
      if [ "${#body}" -le "$limit" ]; then fewest=$middle; else most=$((middle - 1)); fi
    done
    compose $((${#bodies[@]} + 1)) "$count" "$first" "$most"
    bodies+=("$body")
    first=$((first + most))
    [ "$first" -lt "${#images[@]}" ] || break
  done
}

# A comment's heading counts the comments, which lengthens it, so the spread
# runs again under the count it came to until that count holds.
count=1
spread "$count"
while [ "${#bodies[@]}" != "$count" ]; do
  count=${#bodies[@]}
  spread "$count"
done

upsert_pr_comments "$marker" "${bodies[@]}"
echo "published ${#shots[@]} screenshot(s) of PR #$PR in ${#bodies[@]} comment(s)"
