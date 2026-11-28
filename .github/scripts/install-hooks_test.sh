#!/usr/bin/env bash
# Tests install-hooks.sh with real commits in a repo of its own, which holds
# the hooks and their scripts as this repo does, and in a worktree of it under
# .claude/worktrees/, as the pipeline makes them. make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"
root=$(cd "$here/../.." && pwd)

# Git reads no config of this machine's, which could sign commits or bring
# hooks of its own, and commits as an invented person.
: >"$tmp/gitconfig"
export GIT_CONFIG_GLOBAL=$tmp/gitconfig GIT_CONFIG_NOSYSTEM=1 \
  GIT_AUTHOR_NAME='A Person' GIT_AUTHOR_EMAIL=person@example.com \
  GIT_COMMITTER_NAME='A Person' GIT_COMMITTER_EMAIL=person@example.com

repo=$tmp/repo
git init -q -b main "$repo"
mkdir -p "$repo/.githooks" "$repo/.github/scripts"
cp "$root/.githooks/commit-msg" "$repo/.githooks/"
cp "$here/install-hooks.sh" "$here/strip-trailers.sh" "$repo/.github/scripts/"
git -C "$repo" add -A
git -C "$repo" commit -qm 'chore: the hooks'

# records <dir> <message> <expected>: a commit in <dir> with the message is
# recorded with exactly the expected one. Git keeps the message verbatim, so
# that only the hook can have trimmed it.
records() {
  printf '%s' "$2" >"$tmp/message"
  printf '%s' "$3" >"$tmp/expected"
  git -C "$1" commit -q --allow-empty --cleanup=verbatim -F "$tmp/message" &&
    git -C "$1" cat-file commit HEAD | sed '1,/^$/d' >"$tmp/recorded" &&
    cmp -s "$tmp/recorded" "$tmp/expected"
}
with_trailers=$'feat: a page\n\nWhy it changed.\n\nCo-Authored-By: An Agent <agent@example.com>\nClaude-Session: https://example.com/session\n'
without=$'feat: a page\n\nWhy it changed.\n'

bash "$repo/.github/scripts/install-hooks.sh"
check "once switched on, a commit is recorded without the trailers and the blank lines they leave" \
  records "$repo" "$with_trailers" "$without"

# A second repo, switched on from a worktree, as make check there does.
other=$tmp/other
git clone -q "$repo" "$other"
worktree=$other/.claude/worktrees/ticket-1
git -C "$other" worktree add -q -b ticket/1-a-page "$worktree"
bash "$worktree/.github/scripts/install-hooks.sh"
check "switched on in a worktree under .claude/worktrees/, the hook strips them there" \
  records "$worktree" "$with_trailers" "$without"
check "and in the primary checkout, which shares its config" \
  records "$other" "$with_trailers" "$without"

# Worktrees that install at once, as /ship-spec runs them, race for the config's
# lock; here another git holds it.
touch "$other/.git/config.lock"
check "switched on already, it leaves the config alone" \
  bash "$worktree/.github/scripts/install-hooks.sh"
rm "$other/.git/config.lock"

# The files without git, as in an archive of the repo.
mkdir -p "$tmp/archive/.github/scripts"
cp "$here/install-hooks.sh" "$tmp/archive/.github/scripts/"
check "without a repo, it switches nothing on and lets the install go on" \
  env GIT_CEILING_DIRECTORIES="$tmp" bash "$tmp/archive/.github/scripts/install-hooks.sh"

# make deps runs it in any checkout, and every make target an agent runs
# before it commits depends on deps.
switch='bash .github/scripts/install-hooks.sh'
check "make deps switches the hooks on" \
  grep -qxF "$switch" <(make --no-print-directory -n -C "$root" deps)
for target in check e2e fmt build; do
  check "and make $target runs it" \
    grep -qxF "$switch" <(make --no-print-directory -n -C "$root" "$target")
done

finish
