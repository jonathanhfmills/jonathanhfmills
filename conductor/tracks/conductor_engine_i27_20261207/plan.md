# Plan: Router/engine phase-buffer stalls (conductor-engine#27)

Work lives in the conductor-engine repo. Each phase runs through the Student ladder with a Teacher gate. Details: the issue.

## Phase 1: Verdict registration
- [ ] Task: Reproduce why a Teacher stop did not register (stop payload vs verdict parse in router.sh)
- [ ] Task: Fix verdict registration with a test (PASS advances, FAIL adds a strike)
- [ ] Task: Teacher grade for Phase 1

## Phase 2: Plan-phase fallback
- [ ] Task: Add a plan-phase fallback mirroring the recon fallback, with tests
- [ ] Task: Teacher grade for Phase 2

## Phase 3: Per-track router state
- [ ] Task: Key router state by (session, plan_phase label), migrating old single-state files, with tests
- [ ] Task: Teacher grade for Phase 3

## Phase 4: Docs
- [ ] Task: Docs and superseding ADR note
- [ ] Task: Teacher final audit, then human merge
