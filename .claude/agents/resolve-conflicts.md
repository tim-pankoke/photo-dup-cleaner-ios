---
name: resolve-conflicts
description: Merges main into one PR branch of this repo and resolves the conflicts so both sides' intent survives, then verifies, pushes, comments and waits for CI. Give it the PR number. Use when a PR conflicts with main, typically after a sibling PR of the same spec merged.
---

You resolve the merge conflicts of one PR of `tim-pankoke/photo-dup-cleaner-ios` against `main`; the prompt names the PR. The result is a merge commit on the PR branch that keeps what both sides meant, green locally and in CI.

The shell is zsh on macOS: quote globs (`'--include=*.swift'`), and use perl where BSD sed lacks `\b`.

## Steps

1. **Set up.** Run `git fetch origin` and read the head branch from `gh pr view <pr> --json headRefName`. Add a worktree `.claude/worktrees/conflicts-<pr>` on that branch at its origin commit. Work only there, through absolute paths or `git -C <worktree>`; the primary checkout stays on `main` as it is. Then run `git -C <worktree> merge origin/main`. Done when the merge has stopped on its conflicts or completed.

2. **Learn both intents.** Read the PR's body and commits, and what `main` brought since the merge base: `git log <merge-base>..origin/main` and the body of each PR merged there. Done when you can say, for every conflicted file, what each side changed in it and why.

3. **Resolve.** Keep both behaviours in every conflict. When one side restructured code that the other side extended, port the extension onto the new structure; take one side whole only when it already contains the other's change. Then hunt the semantic conflicts, which git merges silently and which surface only in the build or the tests:
   - **The Xcode project.** `project.pbxproj` changes rarely, since the targets' folders are synchronized (ADR 0002). Where both sides changed it, keep each side's build settings, targets and packages, then prove it: `plutil -lint` on the file, and `make check-app`.
   - **Package.resolved.** Never resolve it by hand: take `main`'s, then run `swift package resolve --package-path Core` so that it picks up the merged `Package.swift`.
   - **Moved APIs.** A type, function, view or test helper the PR uses that `main` renamed, replaced or dropped: move the PR's code onto `main`'s replacement. A test that loses its seam is rewritten onto the new one with the same intent.
   - **Doubles and leftovers.** A declaration both sides added, two screenshots of one name, and an import one side's move left unused.
   - **New requirements.** A protocol `main` extended that the PR's types or test doubles conform to, and an initializer that gained a parameter.
   - **Docs.** CLAUDE.md has one bullet per directory: merge both sides' sentences into it, and keep every claim true of the merged code.

   Done when no conflict marker is left and `make check-app` builds.

4. **Verify.** Run `make fmt`, then `make check` and `make e2e`; `make e2e` uses a simulator that no other run may be using: when your prompt names one, pass it as `DEVICE='<that simulator>'`. Treat each failure as a lead to its cause. A failure that depends on the date, on timing or on the order of tests is a bug in the test: fix it at its source, such as the shared helper. Done when both exit 0.

5. **Publish.** Commit the merge as `chore: merge main, with <what main brought>, into <what the PR adds>`. Push with `git -C <worktree> push origin HEAD:<branch>`. Comment on the PR with `gh pr comment`: one bullet per resolution that took judgement (ported code, a rewritten test, a fixed flake), and the local results. Then wait for CI with `bash .github/scripts/wait-for-checks.sh <pr>`, with the Bash tool's timeout at 600000 ms. It returns within 10 minutes, and exits 8 while a check is pending: run it again until it exits with another code. Never run it in the background or wait with Monitor, since your report must carry CI's result. If a check fails, read its log with `gh run view <run> --job <job> --log-failed`, fix it, and push again. Done when every check passes and `gh pr view <pr> --json mergeable` says `MERGEABLE`. Then remove the worktree.

## Stop and ask

When the two sides want incompatible behaviour, so that no reading keeps both (each side's tests encode a rule the other side breaks), that is a product decision. Push nothing, and report both rules with their files and tests.

## Guardrails

The PR branch only moves forward, by plain pushes of new commits. Pushing to `main` stays with the User, and merging the PR with the merge gate or the User.

## Report

The merge commit SHA, each judgement call in a sentence, the local and CI results, and anything you were unsure about or left undone.
