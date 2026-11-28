#!/usr/bin/env bash
# The merge gate: the only way an agent merges a PR (docs/agents/pipeline.md).
# It squash-merges a ticket PR into main. It refuses unless all of these hold:
# - the PR is open, targets main and comes from a branch ticket/<n>-<slug>;
#   spec, docs and chore PRs stay with the User, who also releases, by a tag;
# - it is no draft and carries no needs-human label;
# - GitHub reports it mergeable, without conflicts with main;
# - its head commit has checks, and every one has passed or was skipped.
# It merges the head commit it checked, so a push in between makes it refuse.
# The squash commit is the PR title with "(#<number>)", as a merge by hand is.
#
# Usage: merge-ticket-pr.sh <pr number>
# Exit:  0 merged
#        1 refused for good: not a ticket PR, not open, a draft or needs-human
#        2 conflicts with main: merge main into the PR first
#        3 checks still running, or none reported yet: wait and run it again
#        4 a check failed or was cancelled: fix the PR first
#        5 GitHub refused the merge, e.g. the head moved: run it again
# Env:   MERGE_GATE_WAIT (optional; seconds between mergeability probes, default 5)
# Needs: gh with write access to the repo, and jq.
set -euo pipefail

pr=${1-}
[[ $pr =~ ^[0-9]+$ ]] || { echo "usage: merge-ticket-pr.sh <pr number>" >&2; exit 1; }
wait=${MERGE_GATE_WAIT-5}

refuse() {
  local code=$1
  shift
  echo "PR #$pr is not merged: $*" >&2
  exit "$code"
}

fields='state,baseRefName,headRefName,headRefOid,isDraft,labels,mergeable,title'
view=$(gh pr view "$pr" --json "$fields")
# GitHub works mergeability out lazily and answers UNKNOWN until it has.
for _ in 1 2 3 4 5; do
  [ "$(jq -r .mergeable <<<"$view")" = UNKNOWN ] || break
  sleep "$wait"
  view=$(gh pr view "$pr" --json "$fields")
done
get() { jq -r "$1" <<<"$view"; }

[ "$(get .state)" = OPEN ] || refuse 1 "it is $(get .state | tr '[:upper:]' '[:lower:]'), not open."
[ "$(get .baseRefName)" = main ] || refuse 1 "it targets $(get .baseRefName), not main."
[[ $(get .headRefName) =~ ^ticket/[0-9]+- ]] ||
  refuse 1 "its branch $(get .headRefName) is no ticket branch. Agents merge ticket PRs only; the User merges every other PR."
[ "$(get .isDraft)" = false ] || refuse 1 "it is a draft."
[ "$(get '[.labels[].name] | index("needs-human")')" = null ] || refuse 1 "it carries the label needs-human."
case $(get .mergeable) in
  MERGEABLE) ;;
  CONFLICTING) refuse 2 "it conflicts with main." ;;
  *) refuse 3 "GitHub has not worked out whether it merges cleanly yet." ;;
esac

# gh pr checks exits non-zero while a check is pending or failed, which the
# buckets below tell apart.
buckets=$(gh pr checks "$pr" --json bucket --jq '.[].bucket' 2>/dev/null) || true
[ -n "$buckets" ] || refuse 3 "no checks are reported for its head commit yet."
if grep -qxE 'fail|cancel' <<<"$buckets"; then refuse 4 "a check failed or was cancelled."; fi
if grep -qvxE 'pass|skipping' <<<"$buckets"; then refuse 3 "checks are still running."; fi

head=$(get .headRefOid)
gh pr merge "$pr" --squash --match-head-commit "$head" --subject "$(get .title) (#$pr)" --body "" ||
  refuse 5 "GitHub refused the merge."
echo "Merged PR #$pr at $head."
