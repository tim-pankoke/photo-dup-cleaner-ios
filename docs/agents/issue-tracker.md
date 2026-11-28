# Issue tracker: GitHub

Issues live in `tim-pankoke/photo-dup-cleaner-ios` on GitHub. Use the `gh` CLI for all operations; it infers the repo from `git remote -v`.

## Basics

- **Create**: `gh issue create --title "..." --body "..."`, with a heredoc for multi-line bodies.
- **Read**: `gh issue view <n> --comments --json number,title,body,labels,comments`.
- **Comment**: `gh issue comment <n> --body "..."`.
- **Labels**: `gh issue edit <n> --add-label "..."` / `--remove-label "..."`.
- **Database id** (needed by the sub-issue and dependency endpoints; it is neither the `#number` nor the `node_id`): `gh api repos/{owner}/{repo}/issues/<n> --jq .id`.

Every PR targets `main`, the default and only long-lived branch (ADR 0001).

**PRs as a request surface: no.** _(`/triage` reads this flag.)_

## Specs

A spec has three parts: a file, a PR and a tracking issue. When a skill says "publish the spec to the issue tracker":

1. Write the spec to `docs/specs/<NNNN>-<slug>.md`, numbered one above the highest existing file.
2. Commit it on branch `spec/<NNNN>-<slug>`, together with the grilling log and any GLOSSARY, ADR and research changes from the same session. Open a PR against `main` titled `docs(spec): <title>`.
3. Create the **tracking issue**: title `Spec <NNNN>: <title>`, label `spec`, body linking the spec file and the spec PR. The tracking issue gets `spec` in place of `ready-for-agent`.

Merging the spec PR is the user's approval of the spec.

## Tickets

When a skill says "publish the tickets":

- Create one issue per ticket in dependency order (blockers first), using the issue template of the `to-tickets` skill. Its **Parent** section is the tracking issue.
- Attach each ticket to the tracking issue as a sub-issue: `gh api --method POST repos/{owner}/{repo}/issues/<tracking>/sub_issues -F sub_issue_id=<ticket-db-id>`.
- Add each blocking edge as a native dependency: `gh api --method POST repos/{owner}/{repo}/issues/<ticket>/dependencies/blocked_by -F issue_id=<blocker-db-id>`.
- Label each ticket `ready-for-agent`.

## Frontier query

The frontier of a spec is every sub-issue of its tracking issue that is all of these:

- open
- labelled `ready-for-agent`
- carrying neither `in-progress` nor `needs-human`
- not blocked: `issue_dependencies_summary.blocked_by` is 0

To list the sub-issues: `gh api repos/{owner}/{repo}/issues/<tracking>/sub_issues --paginate`. Order the frontier by issue number.

## Ticket lifecycle

- **Claim**: add `in-progress` before any work.
- **PR open**: the PR targets `main` and its body says `Closes #<ticket>`; merging it closes the ticket, because `main` is the default branch, and unblocks its dependants.
- **Stuck**: the draft PR and the ticket both get `needs-human`, and `in-progress` comes off the ticket. The frontier skips it until the user removes `needs-human`. The next run then continues on the ticket's branch, with `main` merged in, and updates the same PR.

## When a skill says "fetch the relevant ticket"

Run `gh issue view <n> --comments`. If its Parent is a tracking issue, also read the spec file it links.
