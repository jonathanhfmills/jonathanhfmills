# Specification: Track spec Context/Decisions section

## Context

Source issue: https://github.com/HellFireAE/conductor-engine/issues/32 (item 4 only). The issue is the source of truth for the wider problem. This spec links it and does not copy it.

## Decisions

- 2026-12-06: No per-track `CONTEXT.md`. It would duplicate `spec.md`; the repo-level `GLOSSARY.md` and `CONTEXT.md` already hold the terms.
- 2026-12-10: The two conductor-engine#32 tracks are kept on purpose; items 1-3 live in gate_tools_20261206, item 4 (this track) shipped in conductor-engine commit 185350e; ADR 0010 allows several tracks per issue.

## Overview

This track adds a short rule to the engine workflow. Every track `spec.md` carries a `## Context` section that links the GitHub issue, and a `## Decisions` section that records dated decisions, one line each. The change is documentation only, in `conductor-engine/workflow.md`.

## Functional Requirements

### Engine section

A new `## Track spec` section in `workflow.md` states these rules:

- Every track `spec.md` carries a `## Context` section.
- `## Context` is short and points at the GitHub issue, which is the source of truth. It links the issue and does not copy it.
- Every track `spec.md` carries a `## Decisions` section.
- `## Decisions` is a dated list, one line each, appended as each decision is made, in the form `- YYYY-MM-DD: decision`.
- No per-track `CONTEXT.md` is created. It would duplicate `spec.md` and the repo-level `GLOSSARY.md` and `CONTEXT.md`.
- The teacher grades `spec.md` with both sections included.

## Non-Functional Requirements

- The section is short. It adds no more than about 15 lines.
- Wording matches the terse style of the rest of `workflow.md`.
- Each rule is checkable by reading a track's `spec.md`.

## Acceptance Criteria

- `workflow.md` contains a `## Track spec` section that states every rule above.
- The section sits between existing sections and changes no other section.
- The section links no external URL except where needed. It does not copy issue text.
- The change touches only `workflow.md` in the conductor-engine repository.
- Teacher audit returns `VERDICT: PASS`.

## Out of Scope

- Creating a per-track `CONTEXT.md` in any track.
- Backfilling `## Context` or `## Decisions` into existing tracks. Existing tracks are not changed in this track.
- Changing the strike ladder, the Per-task state rules, or any other section of `workflow.md`.
- Adding any lint, CI or tooling gate.
- Items 1 to 3 and any other item of conductor-engine issue #32.
