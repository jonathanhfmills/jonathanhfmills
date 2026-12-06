# Plan: Track spec Context/Decisions section

## Quality Gates

- Teacher audit (`VERDICT: PASS`) against `spec.md` acceptance criteria
- Engine diff touches only `workflow.md`
- `## Track spec` section present and links https://github.com/HellFireAE/conductor-engine/issues/32 only by reference
- No other section of `workflow.md` changed

Work for the engine section happens in `/home/jon/workspace/conductor-engine`. Commit there first, then bump the engine pointer in this repository only when the caller asks.

## Phase 1: Explore

- [ ] Task: Read `/home/jon/workspace/conductor-engine/workflow.md` and note its section order, bullet style and link style
- [ ] Task: Read the sibling track `/home/jon/workspace/conductor/tracks/typescript_styleguide_20261206/` and confirm the track file shape
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 2: Execute

- [ ] Task: Add the `## Track spec` section to `workflow.md` between `## Scales` and `## Guiding Principles`
- [ ] Task: Create the track files `metadata.json`, `spec.md`, `plan.md` and `index.md` in `conductor/tracks/spec_context_section_20261206/`
- [ ] Task: Append the track entry to the end of `conductor/tracks.md`
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 3: Grade

- [ ] Task: Teacher audit of the engine diff against `spec.md` acceptance criteria
- [ ] Task: Address any audit findings inside `owns` only
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)
