# Plan: private issue (HellFireAE/conductor-engine#27)

Work lives in the router hooks, found at `config/.claude/hooks/router.sh` in the HellFireAE repo (not in conductor-engine). PR HellFireAE/HellFireAE#9 merged 2026-12-08. Each phase runs through the Student ladder with a Teacher gate. Details: the issue.

## Phase 1: Verdict registration
- [x] Task: Diagnose why a Teacher stop did not register (static read, 2026-12-07; live payload not yet captured)
- [ ] Task: Capture one live Teacher stop payload to confirm the diagnosis
- [x] Task: Add stderr notes for stops that leave state unchanged, with tests (PR HellFireAE/HellFireAE#9, merged)
- [x] Task: Teacher grade for Phase 1 (PASS, no blocking findings; Claude-only grade, no cross-model check)

## Phase 2 (see issue)
- [x] Task: Write failing tests for issue #27 acceptance 1-5 (see issue) that this phase covers (PR HellFireAE/HellFireAE#10)
- [x] Task: Implement issue #27 acceptance 1-5 (see issue) that this phase covers (PR HellFireAE/HellFireAE#10, merged 2026-12-08)
- [x] Task: Teacher grade for Phase 2 (PASS after one FAIL; Claude-only grade, no cross-model check)

## Phase 3: Scope reconciliation (no code)
Plan is retired (ADR 0011 addendum in the hfae repo; conductor-engine ADR 0025). Verdict registration and the phase switch are covered by compas (do_stop, do_phase) and their tests. The plan-phase fallback is obsolete (superseded by the Teacher plan-lock). Acceptance text stays in the private issue; this file does not quote it.
- [x] Task: Record issue #27 acceptance status here: 1 done, 2 obsolete (Plan retired), 3 done, 4 done (check below passed). owns: this file. Size: at most 15 lines changed.
- [x] Task: Acceptance 4 check at hfae HEAD: run the router, agent-gate and compas suites (rc 0, fail=0); map every assertion removed since hfae commit a1b5a56 to a retired behaviour; no unmapped removal. Read-only; output to scratchpad.
  Result (hfae 86751b7, base a1b5a56): router 3451 cases fail=0, agent-gate 2417 cases fail=0, compas 3340 cases fail=0 (rc 0 each). 539 removed test lines (router 187, agent-gate 159, compas 193) mapped to retired behaviour or an equivalent assertion: R1 16, R2 300, R3 72, M 3, S 148, U 0; no unmapped removal. Map kept outside the repo.
- [x] Task: Teacher grade for Phase 3

## Phase 4: Docs
- [ ] Task: Docs and ADR as required by the issue
- [ ] Task: Teacher final audit, then human merge

## Findings (Phase 1)
See issue #27 and PR HellFireAE/HellFireAE#9 for the diagnosis. PR #9 adds a stderr note for those stops, with tests. Do not change the verdict rule before a live payload is checked.
