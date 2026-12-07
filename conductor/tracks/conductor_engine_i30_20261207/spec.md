# Spec: Status glyph tracker (conductor-engine#30)

Source of truth: GitHub issue HellFireAE/conductor-engine#30 (private repo). This file points to it so the public orchestrator repo does not copy private text.

## Goal
A read-only status board for issues we are responsible for: a machine-readable status label per issue plus a glyph prefix on the title, produced by an idempotent Python script and a report-mode session hook.

## Scope
1. Script, dry-run by default, strips any leading glyph before applying one, never alters the rest of the title.
2. State derived read-only from router/compas state, track metadata and registry, and `gh` issue/PR data.
3. Report-mode hook injects a short summary and never edits issues or deploys.
4. Source lives in conductor-engine, with usage in workflow docs and a short adoption step.

## Out of scope
Registering the hook in any `settings.json` (needs the repo owner's approval), any deploy, and the open product questions the issue lists for the human (repo scope, Jira glyph policy, glyph choice).

## Blocked by
Per-track router state from conductor-engine#27 (track `conductor_engine_i27_20261207`).

## Done when
Plan phases are checked and the Teacher grades each PASS.
