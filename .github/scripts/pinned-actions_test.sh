#!/usr/bin/env bash
# Every Action that the workflows and the repo's composite actions use is
# pinned to a commit SHA, with its version in a comment, such as
# actions/checkout@<SHA> # v7.0.1, so that a tag moved to other code changes
# nothing that runs here. Dependabot updates both together. Only the
# repo's own actions, in .github/actions/, go by their path. make check runs it.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
source "$here/lib/testing.sh"

# unpinned <file...> prints <file>:<line>: <line> for each Action the files use
# that isn't pinned to a commit SHA with its version in a comment.
unpinned() {
  grep -HnE '^[[:space:]]*(- )?uses:' "$@" |
    grep -vE 'uses: \./' |
    grep -vE 'uses: [A-Za-z0-9_.-]+/[A-Za-z0-9_./-]+@[0-9a-f]{40} # v[0-9]+\.[0-9]+\.[0-9]+$' || true
}
pinned() { [ -z "$(unpinned "$@")" ]; }

sha=3d3c42e5aac5ba805825da76410c181273ba90b1
printf '      - uses: actions/checkout@%s # v7.0.1\n' "$sha" >"$tmp/step.yml"
printf '        uses: actions/upload-artifact@%s # v7.0.2\n' "$sha" >"$tmp/named-step.yml"
printf '      - uses: ./.github/actions/select-xcode\n' >"$tmp/local.yml"
printf '      - uses: actions/checkout@v7\n' >"$tmp/tag.yml"
printf '      - uses: actions/checkout@%s\n' "${sha:0:7}" >"$tmp/short.yml"
printf '      - uses: actions/checkout@%s\n' "$sha" >"$tmp/no-comment.yml"
printf '      - uses: actions/checkout@%s # v7\n' "$sha" >"$tmp/major.yml"

check "an Action pinned to a SHA, with its version in a comment, is pinned" pinned "$tmp/step.yml"
check "so is one under a step's name" pinned "$tmp/named-step.yml"
check "the repo's own action goes by its path" pinned "$tmp/local.yml"
check "an Action by its tag is not pinned" fails pinned "$tmp/tag.yml"
check "nor one by a short SHA" fails pinned "$tmp/short.yml"
check "nor one without its version" fails pinned "$tmp/no-comment.yml"
check "nor one with its major version only" fails pinned "$tmp/major.yml"
check "the finding names the file and the line" \
  test "$(unpinned "$tmp/tag.yml")" = "$tmp/tag.yml:1:      - uses: actions/checkout@v7"

files=("$here"/../workflows/*.yml "$here"/../actions/*/action.yml)
check "the workflows use Actions" test -n "$(grep -hE '^[[:space:]]*(- )?uses:' "${files[@]}")"
found=$(unpinned "${files[@]}")
[ -z "$found" ] || echo "$found" >&2
check "every Action in the workflows and the composite actions is pinned" test -z "$found"

finish
