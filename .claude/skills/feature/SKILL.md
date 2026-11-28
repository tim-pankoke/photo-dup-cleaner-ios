---
name: feature
description: Take a requirement through grilling, spec and tickets, ready for /ship-spec.
disable-model-invocation: true
argument-hint: '<requirement>, or a grilling log or spec to resume from'
---

Turn a requirement into approved tickets. The stages and gates are in `docs/agents/pipeline.md`; tracker mechanics are in `docs/agents/issue-tracker.md`. Resume at the first stage whose output does not exist yet.

## 1. Grill

Invoke the `grilling` and `domain-modeling` skills on the requirement. Keep the session log in `docs/grilling/<YYYY-MM-DD>-<slug>.md`: every round's questions, recommendations and answers. Write research findings to `docs/research/`.

The repo is public, so the log is written for the public: no personal data, and nothing about a person's photos.

Done when the frontier is empty and the user has confirmed the shared understanding written at the end of the log.

## 2. Spec

Follow `~/.claude/skills/to-spec/SKILL.md`; if that file is missing, ask the user to run `/to-spec`. Its publish step produces the spec file, the spec PR and the tracking issue described under "Specs" in `docs/agents/issue-tracker.md`.

Done when the spec PR and the tracking issue exist and link to each other.

## 3. Spec gate

Apply the user's review comments to the spec branch until they merge the spec PR.

Done when the spec PR is merged.

## 4. Tickets

Follow `~/.claude/skills/to-tickets/SKILL.md` on the merged spec; if that file is missing, ask the user to run `/to-tickets`. Its publish step follows "Tickets" in `docs/agents/issue-tracker.md`.

Done when the user has approved the breakdown and every ticket is a sub-issue of the tracking issue, with its blocking edges and the `ready-for-agent` label.

## 5. Hand over

Give the user the tracking issue number: `/ship-spec <number>` starts implementation.
