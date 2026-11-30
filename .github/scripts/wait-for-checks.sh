#!/usr/bin/env bash
# Waits for a PR's checks to finish, for at most 9 minutes, and prints them.
# An agent's Bash command may run 10 minutes; one that runs longer is moved to
# the background, where nobody waits for it, and CI often takes longer. So this
# returns before that, and the agent runs it again while it exits 8. The land
# step of the pipeline runs it, and so does resolve-conflicts.
#
# Usage: wait-for-checks.sh <pr>
# Exits 0 when every check passed, 1 when one failed, was cancelled or gh
# failed, and 8, as `gh pr checks` does, when a check is still pending.
# WAIT_SECONDS (default 540) and WAIT_INTERVAL (default 30) change the times.
# Needs: gh.
set -uo pipefail

pr=$1
wait_seconds=${WAIT_SECONDS:-540}
interval=${WAIT_INTERVAL:-30}
deadline=$((SECONDS + wait_seconds))

while :; do
  checks=$(gh pr checks "$pr" 2>&1)
  status=$?
  # Right after a push, GitHub may not list the checks yet.
  if [ "$status" -ne 0 ] && grep -q 'no checks reported' <<<"$checks"; then status=8; fi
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
