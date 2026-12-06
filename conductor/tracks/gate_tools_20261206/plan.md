# Plan: Gate runner, verify-pr and verdict state (conductor-engine issue #32 items 1-3)

## Quality Gates

- Teacher audit (`VERDICT: PASS`) against `spec.md` acceptance criteria
- Engine diff touches only the paths listed in `metadata.json` `owns`
- No project-specific values hardcoded in `scripts/gate-run.sh` or `scripts/verify-pr.sh`
- Each script exits non-zero on failure and zero on pass
- `verdict` is written only by the teacher, as documented in ADR 0022, `workflow.md` and `agents/action.md`

Work for the engine section happens in `/home/jon/workspace/conductor-engine`. Commit there first, then bump the engine pointer in this repository only when the caller asks.

## Phase 1: Gate runner

Phase 1 and Phase 2 run concurrently. Their `owns` paths are disjoint.

- [ ] Task: Write `scripts/gate-run.sh`: take gate commands as arguments after `--`, run them in order, exit non-zero on any failure, no project values
- [ ] Task: Write `docs/gate-runner.md`: flags, exit codes
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 2: verify-pr

Phase 2 runs concurrently with Phase 1.

- [ ] Task: Write `scripts/verify-pr.sh`: take `--pr`, `--repo`, `--allow GLOB`, `--sha`, `--title-regex`, `--base`; at least one check flag required (else exit 2); check PR files vs allow globs, head SHA prefix, title regex, base branch equality
- [ ] Task: Write `docs/verify-pr.md`: flags, exit codes
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 3: Verdict state

Phase 3 starts after Phase 1 and Phase 2 pass their checkpoints.

- [ ] Task: Write `docs/adr/0022-deterministic-gates-and-verdict-state.md`: records the `verdict` field in the per-task state entry, written by the teacher alone; amends ADR 0021
- [ ] Task: Edit `docs/adr/0021-seat-agents-and-per-task-state.md`: Status line only, to note it is amended by ADR 0022
- [ ] Task: Edit `agents/action.md` and `workflow.md`: wire gates, verify-pr and the teacher-written `verdict` into the flow
- [ ] Task: Edit `docs/adr/index.md`, `docs/adr/AGENTS.md` and `ROADMAP.md`: add the ADR 0022 row and the roadmap row
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 4: Grade

- [ ] Task: Teacher audit of the engine diff against `spec.md` acceptance criteria
- [ ] Task: Address any audit findings inside `owns` only
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)
