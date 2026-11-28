# Grilling session: the development workflow (2026-11-28)

## Starting brief

> I want to setup this repo the with the same development workflow as my tim-pankoke-website

## Facts gathered before round 1

- **The website's workflow** (`timpankoke-website`): `/feature` (grill → spec PR and tracking issue → tickets as sub-issues) and `/ship-spec` (workflow `ship-tickets`: implementer → three reviewers → verifier → merge gate → spec check → README PR); four agents; `CLAUDE.md`, `GLOSSARY.md` and `docs/` with ADRs, specs, grilling logs, research and the agents' docs; ticket PRs into `develop`, the User merging `develop` into `master`; the merge gate, the permission rules and the `commit-msg` hook; `make check` as the one gate, run by CI on every PR, with SHA-pinned Actions and Dependabot's auto-merge; the five triage labels plus `spec`, `in-progress` and `needs-human`.
- **This repo**: empty, without a commit, its local branch `master`; public on GitHub, also empty.
- **This machine**: Xcode 27.2 and iPhone simulators; no XcodeGen, Tuist, SwiftLint, SwiftFormat or fastlane.

## Round 1

Every recommendation was accepted.

| #   | Question                         | Recommendation, accepted                                                                                                                                               |
| --- | -------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Q1  | Scope of the session             | The workflow only. The app's product goes through `/feature` afterwards, as spec 0001.                                                                                 |
| Q2  | Branch model                     | One protected `main`; a release is a tag. An iOS app has no deploy on push, so `develop` would protect nothing (ADR 0001).                                             |
| Q3  | Branch protection                | Real protection from the first day, as the repo is public: a PR, green checks, no force push. The merge gate and the permission rules stay on top.                     |
| Q4  | Does the repo stay public?       | Yes. Fixtures are generated or public-domain images, never a photo from a library; screenshots come only from a simulator seeded with them.                            |
| Q5  | The verify stage                 | XCUITest in the simulator, on one iPhone size at first, with the screenshots in the PR. The tests stay as regression cover.                                            |
| Q6  | The project's definition         | A Swift package for the logic and a thin app target with synchronized folders, so that a new file never touches the project file (ADR 0002). No XcodeGen, no Tuist.    |
| Q7  | What `make check` runs           | `swift format lint`, the build with warnings as errors, `swift test`, the script tests. The UI tests are `make e2e`. Apple's `swift format`, so the toolchain is Xcode. |
| Q8  | CI runners                       | `make check` and `make e2e` on a macOS runner for every PR, both required: a public repo's minutes are free.                                                           |
| Q9  | Commit trailers                  | The hook that strips `Co-Authored-By` and `Claude-Session`, and no "Generated with" footer, as on the website.                                                         |
| Q10 | Release and signing              | Out of scope. They get a session of their own once there is an app to ship; `docs/setup.md` lists what is open.                                                        |

## Round 2

Every recommendation was accepted but Q12's, where the User chose (b).

| #   | Question                       | Recommendation                                                                                                                                                       | Answer         |
| --- | ------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------- |
| Q11 | The default branch's name      | `main`; the branch names `ticket/…`, `spec/…` and `screenshots` stay.                                                                                                | as recommended |
| Q12 | Where the scaffold comes from  | (a) No Swift in the port; the scaffold is spec 0001's first ticket. (b) The port includes a minimal scaffold, so that `make check` and `make e2e` are real at once.  | **(b)**        |
| Q13 | How the port lands             | One commit pushed to `main`, since a root commit cannot be a PR; then protection and the labels. The User approves the push and the protection.                      | as recommended |
| Q14 | What is dropped                | `infra/` and the Terraform scripts, the deploy workflow, the Client deny-list, the CV rules, `docs/design.md`, the pnpm, Prettier and ESLint setup.                  | as recommended |
| Q15 | Installing the hook            | `make deps` runs `install-hooks.sh`, and every other target depends on it.                                                                                           | as recommended |
| Q16 | The verify skill               | `verify-in-simulator`: each criterion by the UI test that covers it and its screenshot; a criterion without a UI test goes back to the implementer.                  | as recommended |
| Q17 | Parallel tickets               | One at a time. Raising it needs a simulator and a DerivedData path per slot, decided later.                                                                          | as recommended |
| Q18 | The Xcode version              | `.xcode-version` as the one pin, which CI selects and `make check` compares against.                                                                                 | as recommended |
| Q19 | Dependabot                     | `github-actions` with the auto-merge; the `swift` ecosystem once a `Package.swift` exists, which with Q12 (b) is now.                                                | as recommended |
| Q20 | Records of the session         | This log, ADR 0001 and ADR 0002. No `GLOSSARY.md` until a domain term comes up.                                                                                      | as recommended |

## Round 3

Q12 (b) brought the scaffold's decisions into the session. Every recommendation was accepted.

| #   | Question                  | Recommendation, accepted                                                                                                                                   |
| --- | ------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Q21 | Names                     | Target, scheme and project `PhotoDupCleaner`; the display name "Photo Dup Cleaner" as a placeholder.                                                       |
| Q22 | The bundle ID             | `de.tim-pankoke.PhotoDupCleaner`, and `.UITests` for the UI tests. No development team: the simulator needs none.                                          |
| Q23 | The minimum iOS version   | iOS 26.0, one major version back, with Swift 6 mode and strict concurrency.                                                                                |
| Q24 | The repo's layout         | `App/` with the project, the app target and the UI tests; `Core/` with the package `PhotoDupCleanerCore`, one library until a spec needs more.             |
| Q25 | Frameworks                | SwiftUI, Swift Testing for the package, XCUITest for the UI. No third-party package.                                                                       |
| Q26 | What the scaffold holds   | One screen with the app's name, one function in the package with a unit test, one UI test with a screenshot. No PhotoKit, no permission text, no fixtures. |
| Q27 | The simulator of `make e2e` | One device in a Makefile variable, the newest standard-size iPhone on this machine and on the runner.                                                    |
| Q28 | Language                  | Code, docs, issues and commits in English, and the placeholder screen too; the app's languages are for its own session.                                    |
| Q29 | License                   | None for now, and the README says so: all rights reserved.                                                                                                 |

## Shared understanding

The User confirmed it on 2026-11-28.

- **Scope.** The session ports the workflow and a minimal scaffold. The app's product goes through `/feature` as spec 0001. Release, signing and TestFlight get a session of their own.
- **Branches and guards.** One protected `main`; a release is a tag. Ticket PRs squash-merge into `main` through the merge gate. Protection requires a PR with `make check` and `make e2e` green, and forbids force pushes. The `commit-msg` hook strips Claude's trailers.
- **Pipeline.** `/feature` and `/ship-spec` with the workflow `ship-tickets`, the four agents, the spec check and the README close-out, all on `main`. The verify stage is `verify-in-simulator`. One ticket at a time.
- **Build and CI.** `make check` and `make e2e` as above, on a macOS runner for every PR, with Xcode pinned by `.xcode-version`. Dependabot for `github-actions` and `swift`, with the auto-merge.
- **Scaffold.** As rounds 2 and 3 settled it.
- **Rules of a public repo.** No license; no photo from a library; English.
- **Not ported.** As Q14 lists.

## Facts found while building

- **The runner.** GitHub's image `xcode-27` holds Xcode 27.2 at `/Applications/Xcode_27.2.app`, though 27.1 is its default, so CI selects the pinned one. `macos-latest` is macOS 26 with Xcode 26 only.
- **The simulator.** `iPhone 17` exists on this machine, under iOS 26.3, and on the runner, under iOS 27. `make e2e` takes the newest iOS the device is installed with.
- **The project file.** It was written by hand and proven by the build: `make check` and `make e2e` passed on this machine before the first commit.
- **iPhone only, portrait only.** The scaffold's target says so, as the smallest thing that runs. Neither is a decision about the app: spec 0001 may change both.
