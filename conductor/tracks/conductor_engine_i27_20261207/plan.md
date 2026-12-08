# Plan: private issue (HellFireAE/conductor-engine#27)

Work lives in the router hooks, found at `config/.claude/hooks/router.sh` in the HellFireAE repo (not in conductor-engine). PR HellFireAE/HellFireAE#9 merged 2026-12-08. Each phase runs through the Student ladder with a Teacher gate. Details: the issue.

## Phase 1: Verdict registration
- [x] Task: Diagnose why a Teacher stop did not register (static read, 2026-12-07; live payload not yet captured)
- [ ] Task: Capture one live Teacher stop payload to confirm the diagnosis
- [x] Task: Add stderr notes for stops that leave state unchanged, with tests (PR HellFireAE/HellFireAE#9, merged)
- [x] Task: Teacher grade for Phase 1 (PASS, no blocking findings; Claude-only grade, no cross-model check)

## Phase 2 (see issue)
- [x] Task: Write failing tests for issue #27 acceptance 1-5 (see issue) that this phase covers (PR HellFireAE/HellFireAE#10)
- [x] Task: Implement issue #27 acceptance 1-5 (see issue) that this phase covers (PR HellFireAE/HellFireAE#10, awaiting human merge)
- [x] Task: Teacher grade for Phase 2 (PASS after one FAIL; Claude-only grade, no cross-model check)

## Phase 3 (see issue)
Later work noted in issue #27 comments is out of scope; refresh issue state before Phase 3.

- [x] Task: Write failing tests for issue #27 acceptance 1-5 (see issue) that this phase covers (PR HellFireAE/HellFireAE#10)
- [x] Task: Implement issue #27 acceptance 1-5 (see issue) that this phase covers (PR HellFireAE/HellFireAE#10, awaiting human merge)
- [ ] Task: Teacher grade for Phase 3

## Phase 4: Docs
- [ ] Task: Docs and ADR as required by the issue
- [ ] Task: Teacher final audit, then human merge

## Findings (Phase 1)
See issue #27 and PR HellFireAE/HellFireAE#9 for the diagnosis. PR #9 adds a stderr note for those stops, with tests. Do not change the verdict rule before a live payload is checked.
