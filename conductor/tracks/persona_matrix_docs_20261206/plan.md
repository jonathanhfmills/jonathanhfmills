# Plan: Persona matrix docs (conductor-engine issue #29 phases 2 and 4)

## Quality Gates

- Teacher audit (`VERDICT: PASS`) against `spec.md` acceptance criteria
- Engine diff touches only `docs/persona.md`, `README.md` and `index.md`
- Every canonical wording-map row has a `flight-captain` and a `rocket` value
- The bare `VERDICT: PASS` / `VERDICT: FAIL` lines are unchanged in the Example section
- `index.md` says persona is off by default

Work for the engine section happens in `/home/jon/workspace/conductor-engine`. Commit there first, then bump the engine pointer in this repository only when the caller asks.

## Phase 1: Explore

- [ ] Task: Read `/home/jon/workspace/conductor-engine/docs/persona.md` fully and note its section order, table style and rule style
- [ ] Task: Read `/home/jon/workspace/conductor-engine/README.md` and `/home/jon/workspace/conductor-engine/index.md` and note where the persona link and the off-by-default wording sit
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 2: Execute

- [ ] Task: Edit `docs/persona.md`: add `flight-captain` and `rocket` to the Enable table, the combining sentence and the unknown-value fallback
- [ ] Task: Edit `docs/persona.md`: add `flight-captain` and `rocket` columns to the wording map, and add the `## Example` section
- [ ] Task: Edit `docs/persona.md`: add the user-facing-only rule and the no-subagent-dispatch-prompt rule
- [ ] Task: Edit `README.md` and `index.md`: keep or add the persona link and the one-line `CONDUCTOR_PERSONA` off-by-default mention; fix any wording that says otherwise
- [ ] Task: Create the track files `metadata.json`, `spec.md`, `plan.md` and `index.md` in `conductor/tracks/persona_matrix_docs_20261206/`
- [ ] Task: Append the track entry to the end of `conductor/tracks.md`
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 3: Grade

- [ ] Task: Teacher audit of the engine diff against `spec.md` acceptance criteria
- [ ] Task: Address any audit findings inside `owns` only
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)
