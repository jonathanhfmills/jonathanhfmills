# Specification: Persona matrix docs (conductor-engine issue #29 phases 2 and 4)

## Context

Source issue: https://github.com/HellFireAE/conductor-engine/issues/29 (phases 2 and 4 only). The issue is the source of truth for the wider problem. This spec links it and does not copy it.

## Decisions

- 2026-12-06: persona off by default; user-facing output only (human ruling)

## Overview

This track documents the output persona matrix in the engine. It adds two persona values, `flight-captain` and `rocket`, to the enable table and wording map of `docs/persona.md`, adds a short example section, and states the user-facing-only and no-dispatch-prompt rules. `README.md` links the persona doc. `index.md` already links it and states the off-by-default setting. The change is documentation only.

## Functional Requirements

### Engine docs

- `docs/persona.md` Enable table lists `flight-captain` and `rocket` next to `pirate` and `academic`.
- Values combine comma-separated. Unknown values fall back to canonical wording.
- The wording map has a `flight-captain` column and a `rocket` column for every canonical row.
- VERDICT rows stay wording-only, for a separate sentence above the unchanged bare line.
- `docs/persona.md` has a short `## Example` section: a 2-3 line status transcript per persona (pirate, flight-captain, rocket, academic), each ending with the bare `VERDICT` line unchanged.
- Rules add: persona applies to user-facing output only; persona never appears in subagent dispatch prompts.
- `README.md` links `docs/persona.md` and mentions `CONDUCTOR_PERSONA` (off by default) in one line, in the existing table style.
- `index.md` links `docs/persona.md` and says persona is off by default.

## Non-Functional Requirements

- Existing structure and tone of `docs/persona.md` are kept.
- Wording stays short. Puns stay within the existing rule.
- No other file in the engine changes.

## Acceptance Criteria

- `docs/persona.md` lists four values in the Enable table, with unknown-value fallback and comma-separated combining stated.
- Every canonical row in the wording map has a value in all four persona columns.
- The `## Example` section has one transcript per persona, each with the bare `VERDICT` line unchanged.
- Rules state both the user-facing-only rule and the no-dispatch-prompt rule.
- `README.md` links `docs/persona.md` and mentions `CONDUCTOR_PERSONA` as off by default.
- `index.md` says persona is off by default. No wording says otherwise.
- The change touches only `docs/persona.md`, `README.md` and `index.md` in the conductor-engine repository.
- Teacher audit returns `VERDICT: PASS`.

## Out of Scope

- Phase 3 of conductor-engine issue #29: plugin skills that read `CONDUCTOR_PERSONA`. Those skills live outside the engine. Phase 3 stays open on the issue.
- The landing audit of conductor-engine issue #29. It stays open on the issue.
- Changing grading, strikes, model ladder, gates or state under any persona.
- Changing `workflow.md`, `agents/` or `skills/`.
- Any lint, CI or tooling gate.
