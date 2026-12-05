#!/usr/bin/env bash
# Keeps what the last full make e2e run that passed left, for the commit it
# tested, so that make e2e REUSE=1 can hand it over in place of running the UI
# tests again on the same code: the simulator check of a ticket follows the
# full run of the agent that last changed it, on the same commit, and a full
# run takes many minutes. A run counts only where the worktree had no change
# that git sees, from before its build to its end, so that the commit alone
# names the code it tested.
#
# Usage:
#   last-full-run.sh commit
#     prints HEAD where the worktree has no change, nothing otherwise.
#   last-full-run.sh keep <record> <commit> <screenshots> <result bundle>
#     after a full run that passed on <commit>: where HEAD is still <commit>
#     and the worktree has no change, keeps in the folder <record> a copy of
#     the screenshots and the names of the tests that passed only on their
#     retry, in place of what it kept before; otherwise removes <record>.
#   last-full-run.sh reuse <record> <screenshots>
#     where <record> holds a run of HEAD and the worktree has no change, puts
#     its screenshots in <screenshots>, in place of what that folder held,
#     prints the tests that passed only on their retry, says which run it
#     reused, and exits 0. Otherwise it says why it reuses none, and exits 1.
# Needs: git, and, for keep, what retried-tests.sh needs.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)

# The commit HEAD names, where the worktree has no change that git sees:
# nothing staged or modified, and no file that is neither tracked nor ignored.
clean_head() {
  [ -z "$(git status --porcelain)" ] || return 0
  git rev-parse HEAD
}

case ${1:-} in
  commit)
    clean_head
    ;;
  keep)
    record=$2 commit=$3 screenshots=$4 bundle=$5
    rm -rf "$record"
    [ "$(clean_head)" = "$commit" ] || exit 0
    mkdir -p "$record/screenshots"
    [ ! -d "$screenshots" ] || cp -R "$screenshots/." "$record/screenshots/"
    # Without GITHUB_ACTIONS, so that the names come without the warnings for
    # a run on GitHub.
    env -u GITHUB_ACTIONS bash "$here/retried-tests.sh" "$bundle" >"$record/retried"
    echo "$commit" >"$record/commit"
    ;;
  reuse)
    record=$2 screenshots=$3
    head=$(clean_head)
    if [ -z "$head" ]; then
      echo "make e2e: the worktree has changes, so no earlier run tested this code: running the UI tests"
      exit 1
    fi
    if [ ! -f "$record/commit" ] || [ "$(cat "$record/commit")" != "$head" ]; then
      echo "make e2e: no full run passed on $head before: running the UI tests"
      exit 1
    fi
    rm -rf "$screenshots"
    mkdir -p "$screenshots"
    cp -R "$record/screenshots/." "$screenshots/"
    cat "$record/retried"
    echo "make e2e: reused the full run that passed on $head, with the same code; its screenshots are in $screenshots"
    ;;
  *)
    echo "usage: last-full-run.sh commit | keep <record> <commit> <screenshots> <result bundle> | reuse <record> <screenshots>" >&2
    exit 2
    ;;
esac
