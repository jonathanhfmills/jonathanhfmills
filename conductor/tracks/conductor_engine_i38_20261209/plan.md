# Plan: compas router friction (HellFireAE/conductor-engine#38)

Edit target: a working checkout of HellFireAE/HellFireAE, directory config/.claude/hooks/ (the orchestrator submodule at src/HellFireAE). The installed clone at ~/.claude/hooks/hfae is changed only by the Phase 3 pin bump.

- [ ] Task: Phase 1 - tests first
  - [ ] Add failing cases to compas.test.sh and router.test.sh for auto-register of an unknown label, a Teacher dispatch on a new label, refusal messages that name the unblocking step, and heredoc text that must not trip the guard.
  - [ ] Run both suites and confirm the new cases fail for the stated reason before any implementation.
  - [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)
- [ ] Task: Phase 2 - implement in the edit target
  - [x] Auto-register an unknown label at explore in main_dispatch (compas.sh), under the label lock.
  - [x] Allow the Teacher seat in explore and in a new label.
  - [x] Rewrite main-thread dispatch refusals to name the unblocking next: step.
  - [x] Match the guard patterns at command position only, not inside heredoc bodies.
  - [x] Run the full compas and router test suites.
  - [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)
- [ ] Task: Phase 3 - roll out
  - [x] Open the PR into main for fix/router-friction-i38 (Teacher; needs a token with PR write scope or a human). PR: https://github.com/HellFireAE/HellFireAE/pull/14, squash-merged as c85933329a4984752fadb9227d69872c83274b79.
  - [x] Bump the pin of the installed hook clone by a deliberate commit and re-run the suites against the install. Orchestrator commit f5de04e; make hfae-verify ok (compas 3445/0, router 3451/0, agent-gate 2417/0).
  - [x] Cross-link #27 and comment results on #38 (Teacher posts). Results commented on conductor-engine#38, which stays open for out-of-scope router follow-ups; cross-linked on #27.
  - [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)
