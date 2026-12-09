# Plan: WordPress wp-env, staging and manual-prod procedure (HellFireAE/conductor-engine#39)

Edit target: the conductor-engine docs in the pinned submodule at `conductor-engine/` (files `code_styleguides/wordpress.md`, `workflow.md`, `agents/action.md`, and `docs/adr/`). Docs only. The orchestrator pin bump follows the merge (Phase 3).

- [ ] Task: Phase 1 - confirm numbering and draft the ADR
  - [x] Confirm the ADR numbering gap. On disk the latest ADR is 0024 and no `0025` appears in any git ref (checked 2026-12-09), while the issue says the latest is 0025. Check main, all branches, worktrees and open PRs for an unpublished `docs/adr/0025-*.md`. Check the engine log for 0025 and use 0026.
  - [x] Draft the ADR at `docs/adr/0026-wp-env-staging-manual-prod.md` covering functional requirements 1 to 8 of the spec as the stack-agnostic wp-env, staging, manual-prod rule. Add its entry to `docs/adr/index.md`.
  - [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)
- [ ] Task: Phase 2 - edit the docs
  - [x] `code_styleguides/wordpress.md`: replace DDEV with wp-env throughout (lines 17, 38, 44-45, 60, 67-69, 76-77 and the matching setup and command blocks).
  - [x] `code_styleguides/wordpress.md`: remove `ddev pull wpengine` and its `ddev auth ssh` prerequisite (lines 18 and 70). It is removed, not reversed.
  - [x] `code_styleguides/wordpress.md` line 25: replace "the dev environment" with the local wp-env rehearsal.
  - [x] `code_styleguides/wordpress.md` around lines 115-127: add the prod-to-staging clone gate, classified HIC. Name the acceptable clone-done records (dated human quote in `plan.md`, or an explicit issue or PR comment per `workflow.md` line 141). Use "prod-to-staging clone" or "staging refresh", never "golden clone". A fresh staging deploy follows only after the gate is recorded.
  - [x] `code_styleguides/wordpress.md` around lines 201-209: agents prepare the production fix and stop; a human promotes by hand.
  - [x] `workflow.md` line 139: reword to "agents never write to production; staging is deployed by the pipeline after verification passes".
  - [x] `workflow.md` lines 33 and 127: add the WordPress gate list (Figma comp match, Playwright, axe, PHP tests before staging; automatic staging deploy after pass; human-only production promotion). The logic seat runs Playwright as part of its verify step. The action seat owns the Figma comp match, axe and PHP test verdicts.
  - [x] `agents/action.md`: the action seat owns the WordPress Figma comp match, axe and PHP test verdicts.
  - [x] Check the acceptance criteria in the spec with `grep` over the three files (no DDEV stack references, no "the dev environment", no "golden clone", no "never write directly to staging"). (Teacher grep of all 10 spec criteria over conductor-engine at 3e41bca: PASS)
  - [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)
- [ ] Task: Phase 3 - roll out
  - [x] Teacher opens the PR from the conductor-engine docs branch into main (needs a token with PR write scope, or a human opens it). PR: https://github.com/HellFireAE/conductor-engine/pull/40, squash-merged as 3e41bca6805da58141ef8107aa730553915cee7e.
  - [x] After the PR merges, the orchestrator bumps the conductor-engine pin by a deliberate commit. Never a blind `git submodule update --remote`. (pin bumped to 3e41bca in commit e5b51e7)
  - [x] Teacher posts the result as a comment on HellFireAE/conductor-engine#39. Commented and closed.
  - [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)
