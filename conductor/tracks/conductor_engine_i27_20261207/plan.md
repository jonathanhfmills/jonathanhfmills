# Plan: Router/engine phase-buffer stalls (conductor-engine#27)

Work lives in the router hooks, found at `config/.claude/hooks/router.sh` in the HellFireAE repo (not in conductor-engine). The HellFireAE checkout is on the PR #6 branch, so edits wait for a clean branch. Each phase runs through the Student ladder with a Teacher gate. Details: the issue.

## Phase 1: Verdict registration
- [x] Task: Diagnose why a Teacher stop did not register (static read, 2026-12-07; live payload not yet captured)
- [ ] Task: Capture one live Teacher stop payload (agent_type, last_assistant_message, agent_transcript_path) to confirm which case fired
- [x] Task: Add case-specific stderr notes for grade-phase stops that leave state unchanged, with tests (PR HellFireAE/HellFireAE#9, awaiting human merge; verdict rule itself unchanged until the live payload is captured)
- [x] Task: Teacher grade for Phase 1 (PASS, no blocking findings; Claude-only grade, no cross-model check)

## Phase 2: Plan-phase fallback
- [ ] Task: Add a plan-phase fallback mirroring the recon fallback, with tests
- [ ] Task: Teacher grade for Phase 2

## Phase 3: Per-track router state
- [ ] Task: Key router state by (session, plan_phase label), migrating old single-state files, with tests
- [ ] Task: Teacher grade for Phase 3

## Phase 4: Docs
- [ ] Task: Docs and superseding ADR note
- [ ] Task: Teacher final audit, then human merge

## Findings (Phase 1)
Verdict is skipped silently, state unchanged, in three cases: last non-blank line is not exactly `VERDICT: PASS|FAIL`; transcript fallback empty (path missing, outside the transcript root, or last handback not an exact VERDICT line); `agent_type` not exactly `codex:codex-rescue` (no fallback and no stderr note). Existing tests already cover the transcript fallback. Minimal new test: a grade-phase stop with a near-miss `agent_type`, asserting phase stays grade and a stderr note is printed. Do not change the verdict rule before the live payload is checked.
