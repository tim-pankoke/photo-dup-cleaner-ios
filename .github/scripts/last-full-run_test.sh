#!/usr/bin/env bash
# Tests last-full-run.sh in a git repository of its own, with a fake xcrun for
# the tests that passed only on their retry, and checks how make e2e uses it
# and how many simulators it tests on. make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
source "$here/lib/testing.sh"

# The fake `xcrun xcresulttool get test-results tests` lists one test that
# passed only on its retry, as retried-tests.sh reads it.
cat >"$tmp/bin/xcrun" <<'FAKE'
#!/usr/bin/env bash
[ "$1 $2 $3 $4" = "xcresulttool get test-results tests" ] || { echo "fake xcrun: unsupported: $*" >&2; exit 1; }
jq -n '{testNodes: [{nodeType: "Test Case", nodeIdentifier: "TabsTests/testA()", result: "Passed", children: [
  {nodeType: "Repetition", result: "Failed", children: [{nodeType: "Failure Message", name: "Timed out"}]},
  {nodeType: "Repetition", result: "Passed"}]}]}'
FAKE
chmod +x "$tmp/bin/xcrun"

repo=$tmp/repo
mkdir "$repo"
cd "$repo"
git init -q
git config user.email test@example.com
git config user.name Test
echo 'ignored/' >.gitignore
echo one >file
git add .gitignore file
git commit -q -m one
first=$(git rev-parse HEAD)
mkdir -p ignored/shots ignored/e2e.xcresult
echo png >ignored/shots/01-a.png

last() { bash "$here/last-full-run.sh" "$@" >"$tmp/stdout" 2>"$tmp/stderr"; }
says_nothing() { test ! -s "$tmp/stdout"; }
holds() { test "$(cat "$1")" = "$2"; }

check "a worktree without changes names HEAD" last commit
check "by its commit" holds "$tmp/stdout" "$first"
echo two >file
check "a modified file" last commit
check "names nothing" says_nothing
git checkout -q file
echo new >untracked
last commit
check "a file neither tracked nor ignored names nothing too" says_nothing
rm untracked
echo log >ignored/build.log
last commit
check "an ignored file changes nothing" holds "$tmp/stdout" "$first"

check "keeping the run that passed" last keep ignored/record "$first" ignored/shots ignored/e2e.xcresult
check "keeps its commit" holds ignored/record/commit "$first"
check "a copy of its screenshots" holds ignored/record/screenshots/01-a.png png
check "and the tests that passed only on their retry" grep -qF 'TabsTests/testA(), whose first attempt failed: Timed out' ignored/record/retried
check "without GitHub's warnings" fails grep -qF '::warning' ignored/record/retried

mkdir ignored/verify
echo stale >ignored/verify/99-old.png
check "reusing it on the same commit" last reuse ignored/record ignored/verify
check "hands over its screenshots" holds ignored/verify/01-a.png png
check "in place of what the folder held" test ! -e ignored/verify/99-old.png
check "names the tests that passed only on their retry" printed 'TabsTests/testA(), whose first attempt failed: Timed out'
check "and says which run it reused" printed "make e2e: reused the full run that passed on $first"
check "a folder that does not exist yet is made" last reuse ignored/record ignored/new/verify
check "with the screenshots" holds ignored/new/verify/01-a.png png

echo two >file
check "a worktree with changes reuses nothing" fails last reuse ignored/record ignored/verify
check "and says why" printed 'the worktree has changes'
check "a run kept while the worktree has changes" last keep ignored/record "$first" ignored/shots ignored/e2e.xcresult
check "is not kept, and drops the one before" test ! -e ignored/record
git checkout -q file

last keep ignored/record "$first" ignored/shots ignored/e2e.xcresult
git commit -q --allow-empty -m two
check "a run of another commit is not reused" fails last reuse ignored/record ignored/verify
check "and it says so" printed "no full run passed on $(git rev-parse HEAD) before"
last keep ignored/record "$first" ignored/shots ignored/e2e.xcresult
check "a run whose commit HEAD left during it is not kept" test ! -e ignored/record
check "without a kept run, nothing is reused" fails last reuse ignored/record ignored/verify

check "an unknown command fails" fails last tidy
check "and says how to use it" said 'usage: last-full-run.sh'
cd "$root"

e2e=$(sed -n '/^e2e:/,/^$/p' "$root/Makefile")
check "make e2e reuses a run only with REUSE and without ONLY" grep -qF "if [ -n '\$(REUSE)' ] && [ -z '\$(ONLY)' ] &&" <<<"$e2e"
check "drops the kept run when a full run starts" grep -qF "rm -rf '\$(SCREENSHOTS)' \$(RESULT) \$(if \$(ONLY),,\$(LAST_RUN))" <<<"$e2e"
check "and keeps a full run only once it passed" grep -qF "if [ \$\$status -eq 0 ] && [ -z '\$(ONLY)' ] && [ -n \"\$\$commit\" ]; then" <<<"$e2e"

# make -n prints the commands of make e2e without running them.
tests_on() { make -n -C "$root" e2e "$@" 2>/dev/null | grep -F 'test-without-building' -B1 | tr -d '\\\n'; }
check "make e2e tests on 4 clones of the device" grep -qF -- '-parallel-testing-enabled YES -parallel-testing-worker-count 4' <<<"$(tests_on)"
check "WORKERS sets how many" grep -qF -- '-parallel-testing-worker-count 2' <<<"$(tests_on WORKERS=2)"
check "WORKERS=1 tests on the device itself" grep -qF -- '-parallel-testing-enabled NO' <<<"$(tests_on WORKERS=1)"
check "and so does every run with ONLY" grep -qF -- '-parallel-testing-enabled NO' <<<"$(tests_on ONLY=PhotoDupCleanerUITests/TabsTests)"
# grep reads all that make prints, without -q: with -q it would stop at the
# line it looks for, and make, still printing, would end on a broken pipe,
# which pipefail counts as a failure of the check.
boots() { make -n -C "$root" e2e "$@" 2>/dev/null | grep -F "boot-simulator.sh 'iPhone 17' >/dev/null" >/dev/null; }
check "a run on clones does not boot the device, which xcodebuild clones" fails boots
check "a run on the device itself boots it first" boots WORKERS=1

finish
