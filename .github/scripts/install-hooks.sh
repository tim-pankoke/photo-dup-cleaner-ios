#!/usr/bin/env bash
# install-hooks.sh switches on the git hooks in .githooks/ of the repo it lives
# in, such as the commit-msg hook that strips the Co-Authored-By and
# Claude-Session trailers: it sets git's core.hooksPath to .githooks. Git keeps
# that in the config every worktree of the repo shares, and reads the relative
# path in each worktree's root, so each runs the hooks of its own checkout.
set -euo pipefail

cd "$(dirname "$0")"
# Files without a repo, as in an archive, have no hooks to switch on, and the
# install that runs this goes on.
git rev-parse --git-dir >/dev/null 2>&1 || exit 0
# Git locks the config to write it, so a worktree that installs while another
# writes it would fail: it writes only to switch the hooks on.
[ "$(git config --get core.hooksPath)" = .githooks ] || git config core.hooksPath .githooks
