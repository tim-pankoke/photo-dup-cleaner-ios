---
name: ship-spec
description: Implement a spec's tickets as reviewed, simulator-verified PRs and merge each into main once green, with the ship-tickets workflow, until the spec has no ticket left; then check the spec on main and close it out.
disable-model-invocation: true
argument-hint: '<spec tracking issue number>'
---

1. **Preflight.** Every check below must pass; otherwise stop and name the one that fails.
   - `gh auth status` is logged in, and `git remote get-url origin` points at `tim-pankoke/photo-dup-cleaner-ios`.
   - After `git fetch origin`, local `main` equals `origin/main` and the working tree is clean.
   - `make check-xcode` passes, and `xcrun simctl list devices booted` lists no device another run could be using.
   - `bash .github/scripts/slot-simulators.sh 'iPhone 17' 2` exits 0 and prints the names in `SLOT_DEVICES` at the top of `.claude/workflows/ship-tickets.js`. It creates a slot's simulator where it is missing.
   - The tracking issue is open and labelled `spec`, and its frontier (the query in `docs/agents/issue-tracker.md`) is non-empty, or every sub-issue is closed: then the run only checks the spec on main and closes it out.
2. **Run.** Call the Workflow tool with `name: "ship-tickets"` and `args: {"spec": <number>}`. It ships up to two tickets at a time, each on its own simulator, and lands one PR at a time. The run merges each green ticket PR into `main` and goes on with the tickets that unblocks; add `"merge": false` only when the user asks to merge by hand. A release stays with the user.
3. **Report.** When the workflow finishes, give the user one line per ticket: the PR link, `merged`, `ready` or `needs-human` (with why it was not merged), and the count of open review findings. A ticket with status `error` has no PR: remove `in-progress` from its issue so the next run picks it up again, and include it in the report. When the result has a `specCheck`, add how many user stories passed, failed or are not-applicable on main, and the tickets filed for the failures; with a `closeOut`, the README PR and whether the tracking issue is closed. Then send a push notification with the same news in one sentence.

Done when the workflow has returned and the user has the report: the spec is closed out, or the report names what it waits on (a `needs-human` or `error` ticket, or the tickets the spec check filed).
