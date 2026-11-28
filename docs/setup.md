# Setup and release

The steps only the User can do. Each says when it is due.

## 1. Branch protection and labels

Done with the repo's first commit: `main` is protected (a PR, with the checks `make check` and `make e2e` green, and no force push), and the labels of `docs/agents/triage-labels.md` exist.

When a CI job is renamed, the required checks in the repo's settings (Branches → `main`) need the new name, or no PR can merge.

## 2. Xcode

Install the Xcode that `.xcode-version` names, and an iOS simulator runtime with the device the Makefile's `DEVICE` names. To move to a newer Xcode, change `.xcode-version` in a PR, and with it `runs-on` in `.github/workflows/ci.yml` where the runner image no longer holds that version.

## 3. Releasing: not set up yet

A release will be a tag on `main` that the User pushes (ADR 0001). Everything behind it is open and gets a grilling session of its own, once there is an app to ship:

- the Apple Developer team, and how the app is signed;
- whether the bundle ID `de.tim-pankoke.PhotoDupCleaner` stays, which is final once the app is on App Store Connect;
- who archives and uploads to TestFlight: the User in Xcode, or CI;
- the version scheme behind `MARKETING_VERSION` and the build number.

Until then the project sets no development team, and the app runs in the simulator only.
