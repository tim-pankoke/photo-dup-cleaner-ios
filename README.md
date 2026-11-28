# photo-dup-cleaner-ios

An iOS app that finds duplicate photos in your photo library and helps you clean them up.

It is at its start: the app shows one screen with its name. What it does comes with its first spec.

## Development

You need Xcode in the version `.xcode-version` names, and `jq`.

| Command      | Does                                                                                     |
| ------------ | ---------------------------------------------------------------------------------------- |
| `make check` | the format lint, the no-network check, the unit tests, the app's build with warnings as errors, the script tests |
| `make e2e`   | the UI tests on an iPhone simulator; their screenshots land in `artifacts/e2e/`          |
| `make run`   | builds the app and launches it on the simulator                                          |
| `make fmt`   | formats the Swift code                                                                   |

The app's logic is the Swift package in `Core/`; `App/` holds the Xcode project with the SwiftUI app and its UI tests. Open `App/PhotoDupCleaner.xcodeproj` in Xcode.

## How the repo is worked on

A requirement becomes code through a pipeline of Claude Code skills and agents: an interview that settles the decisions, a spec, tickets, then one reviewed and simulator-verified pull request per ticket. `docs/agents/pipeline.md` describes it, and `CLAUDE.md` the conventions.

## License

No license: all rights reserved. You may read the code; it is not offered for reuse.
