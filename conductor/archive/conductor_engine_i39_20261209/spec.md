# Spec: WordPress wp-env, staging and manual-prod procedure (HellFireAE/conductor-engine#39)

Source of truth: GitHub issue HellFireAE/conductor-engine#39 "Align docs with the wp-env, staging, manual-prod procedure for WordPress sites" (open).

## Overview
The conductor-engine docs still describe a DDEV-based WordPress flow, a `ddev pull wpengine` database sync that runs in the wrong direction, and a "dev environment" that does not exist. The owner procedure, dated 2026-12-09, replaces that with a stack-agnostic rule set:

(a) Local rehearsal runs on wp-env, not DDEV.
(b) The logic, feelings and action seats verify before staging: Figma comp match, Playwright, axe, PHP tests.
(c) Staging deploys automatically after verification passes.
(d) Production is never deployed by an agent or a pipeline. A human promotes by hand.
(e) The production database is the source of truth. A human clones prod to staging and records it done. Only then is a fresh staging deploy triggered.

This track aligns the conductor-engine docs with that procedure and records it as ADR 0026 (number confirmed in Phase 1; see the plan). It changes docs only.

Decisions already made by the maintainer (decided, not open):
- `ddev pull wpengine` is removed, not reversed.
- "the dev environment" in the WordPress styleguide maps to the local wp-env rehearsal.
- The prod-to-staging clone is classified HIC (human only), not HITLFE.

## Relation to #27
None. #27 is not touched and no cross-link is needed.

## Functional requirements
1. `code_styleguides/wordpress.md`: replace every DDEV reference with wp-env (`wp-env start`, WP-CLI and tooling run through wp-env).
2. `code_styleguides/wordpress.md`: remove the `ddev pull wpengine` flow and its prerequisite (`ddev auth ssh`) from the setup and command sections.
3. `code_styleguides/wordpress.md` line 25: replace "the dev environment" with the local wp-env rehearsal. Deploy-once-per-track language stays tied to the staging deploy the pipeline runs after verification.
4. `code_styleguides/wordpress.md` around lines 115-127: add a prod-to-staging clone gate. A human clones prod to staging and records it done. Acceptable records are a dated human quote in `plan.md` or an explicit issue or PR comment (see `workflow.md` line 141). The gate is HIC (human only). Do not call it a "golden clone": that term collides with Golden Sample/Release in the glossary. Use "prod-to-staging clone" or "staging refresh". A fresh staging deploy is triggered only after the gate is recorded.
5. `code_styleguides/wordpress.md` around lines 201-209: agents prepare the production fix and stop. A human promotes to production by hand. No agent or pipeline deploys to production.
6. `workflow.md` line 139: reword "Agents never write directly to staging or production" so it does not contradict auto-staging. The rule becomes: agents never write to production; staging is deployed by the pipeline after verification passes.
7. `workflow.md` at lines 33 and 127: add the WordPress gate list. Logic seat runs Playwright as part of its verify step; action seat owns the Figma comp match, axe and PHP test verdicts (see requirement 8). Staging deploys automatically after verification passes. Production is promoted by a human.
8. `agents/action.md`: the action seat owns the WordPress Figma comp match, axe and PHP test verdicts. Playwright is run by the logic seat.
9. ADR 0026 in `docs/adr/` (conductor-engine): record the stack-agnostic rule set in functional requirements 1 to 8 as the wp-env, staging, manual-prod rule. Add its index entry.
10. The clone gate (requirement 4) is classified HIC in the docs, not HITLFE.

## Acceptance criteria
- `grep -i ddev` over `code_styleguides/wordpress.md` finds no reference to the local dev stack or to `ddev pull wpengine`. Any remaining mention is limited to a note that DDEV is no longer the rehearsal stack.
- The text "the dev environment" no longer appears in `code_styleguides/wordpress.md`.
- `workflow.md` no longer states that agents never write to staging. It states that agents never write to production.
- The WordPress gate list appears in `workflow.md` at both target locations, with the same four checks.
- The prod-to-staging clone gate is labelled HIC, names the acceptable clone-done records, and does not use the term "golden clone".
- The production-promotion text says agents prepare the fix and stop, and a human promotes by hand.
- `agents/action.md` assigns the Figma, axe and PHP verdicts to the action seat.
- ADR 0026 exists in conductor-engine `docs/adr/` with an index entry, and its number does not collide with an existing or pending ADR.
- No code, pipeline, or production-promotion behaviour changes.

## Out of scope
- Code changes of any kind.
- Pipeline changes (staging auto-deploy wiring, deploy scripts such as `scripts/deploy-migrations.sh`).
- Any change to production promotion mechanics. The docs describe the existing manual promotion; they do not alter it.
- Issue #27 and its scope.
- Reversing `ddev pull wpengine` (removed by decision).
