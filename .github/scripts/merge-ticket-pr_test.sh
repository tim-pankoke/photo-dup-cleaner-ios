#!/usr/bin/env bash
# Tests merge-ticket-pr.sh against a fake gh that serves one PR and its checks.
# make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"

# The fake gh answers `pr view` with $tmp/pr.json (or, while $tmp/unknown
# counts down, the same PR with mergeable UNKNOWN), `pr checks` with the
# buckets in $tmp/buckets, and records each `pr merge` in $tmp/merges. A
# $tmp/merge.error makes `pr merge` fail with its text.
cat >"$tmp/bin/gh" <<'FAKE'
#!/usr/bin/env bash
case "$1 $2" in
  "pr view")
    if [ -s "$FAKE_GH/unknown" ] && [ "$(cat "$FAKE_GH/unknown")" -gt 0 ]; then
      echo $(($(cat "$FAKE_GH/unknown") - 1)) >"$FAKE_GH/unknown"
      jq '.mergeable = "UNKNOWN"' "$FAKE_GH/pr.json"
    else
      cat "$FAKE_GH/pr.json"
    fi
    ;;
  "pr checks")
    [ -s "$FAKE_GH/buckets" ] || { echo "no checks reported on the 'ticket/7-x' branch" >&2; exit 1; }
    cat "$FAKE_GH/buckets"
    grep -qx pass "$FAKE_GH/buckets" && ! grep -qvx pass "$FAKE_GH/buckets" || exit 8
    ;;
  "pr merge")
    if [ -f "$FAKE_GH/merge.error" ]; then cat "$FAKE_GH/merge.error" >&2; exit 1; fi
    shift 2
    printf '%s\n' "$*" >>"$FAKE_GH/merges"
    ;;
  *) echo "fake gh: unsupported command: $*" >&2; exit 1 ;;
esac
FAKE
chmod +x "$tmp/bin/gh"
export FAKE_GH=$tmp MERGE_GATE_WAIT=0

# pr <jq update>: the PR, a green ticket PR changed by the update.
pr() {
  jq -n '{state: "OPEN", baseRefName: "main", headRefName: "ticket/7-scan-the-library",
    headRefOid: "abc123", isDraft: false, labels: [{name: "ready-for-agent"}],
    mergeable: "MERGEABLE", title: "feat: scan the library"}' | jq "${1:-.}" >"$tmp/pr.json"
}
checks() { printf '%s\n' "$@" >"$tmp/buckets"; }
reset() { pr; checks pass pass; rm -f "$tmp/merges" "$tmp/merge.error" "$tmp/unknown"; }

# gate <expected exit code>: the gate on PR 7 exits with that code.
gate() {
  local code=0
  bash "$here/merge-ticket-pr.sh" 7 >/dev/null 2>"$tmp/stderr" || code=$?
  [ "$code" = "$1" ]
}
merged() { [ -s "$tmp/merges" ]; }
untouched() { [ ! -e "$tmp/merges" ]; }

reset
check "a green ticket PR is merged" gate 0
check "it is squash-merged as the head commit it checked, titled with its number" \
  grep -qxF -- '7 --squash --match-head-commit abc123 --subject feat: scan the library (#7) --body ' "$tmp/merges"

reset
checks pass skipping
check "a skipped check does not hold the merge up" gate 0

for refusal in \
  '.headRefName = "spec/0003-x"|a spec PR' \
  '.headRefName = "chore/readme"|a chore PR' \
  '.headRefName = "ticket/x"|a branch that only starts like a ticket branch' \
  '.baseRefName = "develop"|a PR against develop' \
  '.baseRefName = "release"|a PR against another branch than main' \
  '.state = "MERGED"|a merged PR' \
  '.state = "CLOSED"|a closed PR' \
  '.isDraft = true|a draft' \
  '.labels += [{name: "needs-human"}]|a PR labelled needs-human'; do
  reset
  pr "${refusal%%|*}"
  check "${refusal#*|} is refused for good" gate 1
  check "${refusal#*|} is left unmerged" untouched
done
reset
pr '.headRefName = "chore/readme"'
gate 1 || true
check "the refusal says the User merges every PR but ticket PRs" said 'the User merges every other PR'

reset
pr '.mergeable = "CONFLICTING"'
check "a PR that conflicts with main is refused as a conflict" gate 2
check "the refusal says it conflicts with main" said 'conflicts with main'

reset
echo 2 >"$tmp/unknown"
check "a PR GitHub has not worked out yet is merged once it has" gate 0
reset
echo 9 >"$tmp/unknown"
check "a PR GitHub never works out is refused, to be tried again" gate 3

reset
checks pass pending
check "a PR with a check still running is refused, to be tried again" gate 3
check "the refusal says checks are still running" said 'still running'
reset
checks
check "a PR without checks yet is refused, to be tried again" gate 3

reset
checks pass fail
check "a PR with a failed check is refused as failed" gate 4
check "the refusal says a check failed" said 'check failed'
reset
checks pass cancel
check "a PR with a cancelled check is refused as failed" gate 4

reset
echo 'GraphQL: Head branch was modified. Review and try the merge again.' >"$tmp/merge.error"
check "a merge GitHub refuses, as when the head moved, is reported to be tried again" gate 5
check "the refusal shows GitHub's answer" said 'Head branch was modified'

reset
check "a PR number is required" bash -c "! bash '$here/merge-ticket-pr.sh' 2>/dev/null"
check "a PR number must be a number" bash -c "! bash '$here/merge-ticket-pr.sh' '7; echo' 2>/dev/null"
check "neither is merged" untouched

finish
