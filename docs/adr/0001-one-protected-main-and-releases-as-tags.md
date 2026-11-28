# One protected main, and releases as tags

The pipeline comes from `timpankoke-website`, which keeps two branches: ticket PRs merge into `develop`, which deploys staging, and the User merges `develop` into `master`, which deploys production. This repo keeps one branch, `main`. Ticket PRs are squash-merged into it, and a release is a tag on it that only the User pushes. We chose this because an iOS app has no deploy on push: nothing reaches anyone until an archive is uploaded to App Store Connect, so a second branch would hold finished work back from nothing.

## Considered Options

- **`develop` and `master`, as on the website**: rejected. The website's `develop` exists so that finished work collects on staging before it goes live. Here a merge into `main` reaches no user, and the release step the User wants is the tag.

## Consequences

- The tooling ported from the website targets `main`: the merge gate, `/ship-spec`, the workflow `ship-tickets`, the permission rules in `.claude/settings.json` and the spec check that runs after a spec's last ticket.
- The repo is public, so GitHub protects `main` for real: a PR with green checks, no force push. On the website the merge gate and the permission rules stood in for that; here they stay on top of it, since the gate also refuses drafts, `needs-human` PRs and every PR that is no ticket PR.
- Should a release ever need a fix while `main` holds unreleased work, the fix branches off the release's tag. That is the case a `master` would have covered, and it is rare enough to handle when it comes.
