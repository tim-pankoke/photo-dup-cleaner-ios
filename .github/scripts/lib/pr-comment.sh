# shellcheck shell=bash
# Sourced by the CI scripts that keep comments of their own on a PR. GitHub
# refuses a comment longer than 262,144 characters.

# upsert_pr_comments <marker> <body>... keeps the PR's comments that start with
# <marker> as the bodies, in their order: it updates the comments that earlier
# runs posted, oldest first, posts the bodies left over as new comments, and
# deletes the comments left over. Each <body> starts with <marker>, so that the
# next run finds it. Needs REPO, PR and gh.
upsert_pr_comments() {
  local marker=$1 found ids body i=0
  shift
  # The PR's comments arrive as one JSON array per page.
  found=$(gh api --paginate "repos/$REPO/issues/$PR/comments" |
    jq -rn --arg marker "$marker" '[inputs[] | select(.body | startswith($marker)) | .id] | sort | map(tostring) | join(" ")')
  read -r -a ids <<<"$found"
  # gh reads the body from stdin: on Linux, no argument to a command may be
  # 128 KiB long, and a comment may be twice that.
  for body; do
    if [ "$i" -lt "${#ids[@]}" ]; then
      printf '%s' "$body" | gh api --method PATCH "repos/$REPO/issues/comments/${ids[i]}" -F body=@- >/dev/null
    else
      printf '%s' "$body" | gh api --method POST "repos/$REPO/issues/$PR/comments" -F body=@- >/dev/null
    fi
    i=$((i + 1))
  done
  while [ "$i" -lt "${#ids[@]}" ]; do
    gh api --method DELETE "repos/$REPO/issues/comments/${ids[i]}" >/dev/null
    i=$((i + 1))
  done
}
