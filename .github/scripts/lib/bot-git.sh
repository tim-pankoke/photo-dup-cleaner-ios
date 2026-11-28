# shellcheck shell=bash
# Sourced by the CI scripts that push to a branch as the Actions bot.

# bot_git runs git as the Actions bot, authenticated through gh, which reads
# GH_TOKEN.
bot_git() {
  git -c credential.helper= -c 'credential.helper=!gh auth git-credential' -c commit.gpgsign=false \
    -c user.name='github-actions[bot]' -c user.email='41898282+github-actions[bot]@users.noreply.github.com' "$@"
}

# check_out_branch <dir> <remote> <branch> makes <dir> a new repo on the tip of
# the remote's branch, or on a new branch of that name while the remote has none.
check_out_branch() {
  local dir=$1 remote=$2 branch=$3 ls_remote_status=0
  git init -q "$dir"
  # With --exit-code, ls-remote exits 2 when the remote has no such branch.
  bot_git ls-remote --exit-code --heads "$remote" "$branch" >/dev/null || ls_remote_status=$?
  case $ls_remote_status in
    0)
      bot_git -C "$dir" fetch -q --depth=1 "$remote" "$branch"
      git -C "$dir" checkout -q -B "$branch" FETCH_HEAD
      ;;
    2) git -C "$dir" checkout -q --orphan "$branch" ;;
    *) exit "$ls_remote_status" ;;
  esac
}
