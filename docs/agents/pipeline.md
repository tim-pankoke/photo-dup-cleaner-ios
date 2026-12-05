# Pipeline

How a requirement becomes merged code. Two user-invoked skills drive it: `/feature` covers grilling, spec and tickets, and `/ship-spec` covers implementation. The user holds the gates up to the tickets. From there `/ship-spec` runs on its own: it merges each ticket PR into `main` once the merge gate passes it. The release stays with the user.

The pipeline comes from `timpankoke-website`. It differs where an iOS app does: one branch `main` in place of `develop` and `master` (ADR 0001), and the simulator in place of the browser.

| Stage   | Driver                                                                              | Output                                                                                                                                           | Gate                                                                                                                                          |
| ------- | ----------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------- |
| Grill   | `/feature` → `grilling` + `domain-modeling`                                         | `docs/grilling/<date>-<slug>.md`; GLOSSARY, ADR and research updates                                                                             | User confirms the shared understanding                                                                                                        |
| Spec    | `/feature` → `to-spec`                                                              | `docs/specs/<NNNN>-<slug>.md` in a spec PR, plus a tracking issue labelled `spec`                                                                | User merges the spec PR                                                                                                                       |
| Tickets | `/feature` → `to-tickets`                                                           | Sub-issues of the tracking issue with blocking edges, labelled `ready-for-agent`                                                                 | User approves the breakdown                                                                                                                   |
| Ship    | `/ship-spec <spec>` → workflow `ship-tickets` (`.claude/workflows/ship-tickets.js`) | One PR per ticket, merged into `main`, until the spec has none left; then the spec checked on `main`, a README PR, and the tracking issue closed | The merge gate (`.github/scripts/merge-ticket-pr.sh`): a ticket PR against `main`, no draft, no `needs-human`, no conflict, every check green |
| Release | User tags `main`                                                                    | Not set up yet: `docs/setup.md`                                                                                                                  | —                                                                                                                                             |

`main` is protected on GitHub: it changes only through a PR whose checks `make check` and `make e2e` are green, and never by a force push. For now CI skips its `make e2e` job, and a skipped check counts as passed, both on GitHub and at the merge gate. The merge gate stands on top of that, since it also refuses a draft, a `needs-human` PR and every PR that is no ticket PR.

## Ship, per ticket

1. **Implement**: the `implementer`, in its own worktree `.claude/worktrees/ticket-<n>` on branch `ticket/<n>-<slug>` off `main`, test-first, until `make check` and `make e2e` are green.
2. **Review**: three `reviewer`s run in parallel, one per axis: the Standards and Spec axes of `code-review`, plus a security review. The `implementer` fixes every finding. Each fix agent starts fresh, and gets the report of the agent that implemented the ticket: what it built, and the code and test of each acceptance criterion. Two rounds; when the second still reports a violation, one more round fixes only the violations. Judgement findings still reported stay open in the PR; a violation still reported makes the ticket stuck.
3. **Verify**: the `verifier` checks each acceptance criterion with `verify-in-simulator`: by the UI test that covers it, run in the simulator, and the screenshot that test keeps. A criterion with a surface on the screen and no UI test fails. The `implementer` fixes each failure. Where the agent before it, the implementer or a fix, ended with a full `make e2e` that passed on the commit the check finds, the check takes that run's screenshots (`make e2e REUSE=1`) instead of running the UI tests again on the same code.
4. **Hand-off**: the PR carries the acceptance map, the review log and the screenshots (served from the `screenshots` branch). A hand-off that opens no PR, as when Claude Code's permission check denies `gh pr create`, ends the ticket with `error` and the command and its message; the next run continues from the pushed branch.
5. **Land**: one PR at a time, an agent waits for CI and runs the merge gate. CI can outlast one command, and a command that runs past 10 minutes goes to the background, where nobody waits for it. So the agent waits with `.github/scripts/wait-for-checks.sh`, which returns within 9 minutes, and runs it again until no check is pending. GitHub starts no checks on a PR that conflicts with `main`, so the script reports the conflict instead of waiting for them. The land agent also puts the primary checkout back on `main` if another agent left it on another branch. A conflict with `main` goes to `resolve-conflicts` and a red check to the `implementer`, then the gate runs again. A PR still not merged after 4 tries gets `needs-human`.

A ticket still red after 3 fix attempts, or with a violation still open, becomes a draft PR. The PR and the ticket both get `needs-human`, and the run continues with the other tickets. The limits are constants at the top of the workflow script.

A run starts with the current frontier: the spec's open, unblocked `ready-for-agent` tickets. Each time a ticket finishes, the run reads the frontier again and takes the next ticket, such as one a merge has unblocked. It ends when no frontier ticket is left: the spec is done, or the rest waits behind a `needs-human` ticket. With `merge: false` it stops at ready PRs instead, and the user merges them and runs `/ship-spec` again.

The run ships **up to two tickets at a time**, one per slot. Each ticket has its own worktree, and with it its own builds. Each slot runs its UI tests on its own simulator: slot 1 on `iPhone 17`, slot 2 on `iPhone 17 (slot 2)`. A full `make e2e` runs on 4 clones of it at once, which xcodebuild makes and removes. `/ship-spec`'s preflight creates the second with `.github/scripts/slot-simulators.sh`, at the iOS of the first. Every agent of a slot that may run the UI tests is told its simulator, and shuts down only that one. Two slots is the ceiling because a spec's tickets mostly depend on one another in a chain, so rarely more than two are unblocked at once. The list `SLOT_DEVICES` in the workflow script is where it would go up. Landing stays one PR at a time.

Where two ticket PRs are open at once, as when two slots finish close together or after a run with `merge: false`, the second conflicts with `main` once the first is merged. The agent `resolve-conflicts` merges `main` into one such PR: it resolves the conflicts, verifies, pushes and comments. The Land step runs it, and so can the user on any PR.

## Ship, per spec

Once every ticket of the spec is closed, the run checks the spec as a whole, since tickets checked one by one on their branches can still break each other as they merge. A run that starts with every ticket closed does only this.

1. **Spec check**: the `verifier` checks each user story of the spec on `main`. A failure the run confirms becomes a `ready-for-agent` ticket of the spec, for the next `/ship-spec` run; the run itself stops there.
2. **Close-out**: once the check is clean, the `implementer` opens a `docs(readme)` PR against `main` with what the spec gives the app, for the user to merge, and the tracking issue is closed with a comment on the check.

## Agents

The roles with their own agent in `.claude/agents/`, each usable outside `/ship-spec` too:

| Agent               | Does                                          | Changes code                                             |
| ------------------- | --------------------------------------------- | -------------------------------------------------------- |
| `implementer`       | implements a ticket, every fix, the README PR | yes, test-first, in its worktree                         |
| `reviewer`          | one review axis of one change                 | no: Edit and Write are denied                            |
| `verifier`          | criteria or user stories in the simulator     | no: Edit is denied; it leaves only the run's screenshots |
| `resolve-conflicts` | merges `main` into a conflicting PR           | yes, the merge                                           |

They run on the session's model. The workflow runs the rest inline: the frontier, land and stuck agents on Haiku, since they only run commands and report, and the hand-off on Sonnet.

## Agents never

- push to `main`, push a tag, create a release, or approve a PR;
- merge a PR other than through the merge gate, which merges ticket PRs into `main` only: spec, docs and chore PRs stay with the user;
- run the app on a device, or with a person's photo library;
- put a secret, a signing certificate, a photo from anyone's library or personal data anywhere in the repo, issues or PRs: the repo is public.
