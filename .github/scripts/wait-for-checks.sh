#!/usr/bin/env bash
# Waits for a PR's checks to finish, for at most 9 minutes, and prints them.
# An agent's Bash command may run 10 minutes; one that runs longer is moved to
# the background, where nobody waits for it, and CI often takes longer. So this
# returns before that, and the agent runs it again while it exits 8. The land
# step of the pipeline runs it, and so does resolve-conflicts.
#
# Usage: wait-for-checks.sh <pr>
# Exits 0 when every check passed, 1 when one failed, was cancelled or gh
# failed, 2, as the merge gate does, when the PR has no checks because it
# conflicts with main, and 8, as `gh pr checks` does, when a check is still
# pending.
# WAIT_SECONDS (default 540) and WAIT_INTERVAL (default 30) change the times.
# Needs: gh.
set -uo pipefail

pr=$1
wait_seconds=${WAIT_SECONDS:-540}
interval=${WAIT_INTERVAL:-30}
deadline=$((SECONDS + wait_seconds))
conflicts=0

while :; do
  checks=$(gh pr checks "$pr" 2>&1)
  status=$?
  # Right after a push, GitHub may not list the checks yet. It never will while
  # the PR conflicts with main, since it starts no workflow on such a PR. It can
  # report a conflict that the push just resolved, so two looks in a row count.
  if [ "$status" -ne 0 ] && grep -q 'no checks reported' <<<"$checks"; then
    status=8
    if [ "$(gh pr view "$pr" --json mergeable --jq .mergeable 2>/dev/null)" = CONFLICTING ]; then
      conflicts=$((conflicts + 1))
      if [ "$conflicts" -ge 2 ]; then
        echo "PR #$pr conflicts with main, so GitHub starts no checks: merge main into it first"
        exit 2
      fi
    else
      conflicts=0
    fi
  fi
  [ "$status" -eq 8 ] && [ $((SECONDS + interval)) -le "$deadline" ] || break
  sleep "$interval"
done
printf '%s\n' "$checks"
case $status in
  0) echo "every check of PR #$pr passed" ;;
  8) echo "a check of PR #$pr is still pending after ${wait_seconds}s: run this again" ;;
  *) echo "a check of PR #$pr failed, or gh did (exit $status)"; status=1 ;;
esac
exit "$status"
