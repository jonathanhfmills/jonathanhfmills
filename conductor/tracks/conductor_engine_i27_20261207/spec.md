# Spec: Router/engine phase-buffer stalls (conductor-engine#27)

Source of truth: the GitHub issue HellFireAE/conductor-engine#27 (private repo). Its body and comments hold the acceptance criteria and charter. This file is a pointer so the public orchestrator repo does not copy private text.

## Goal
A Student/Teacher run never stalls on router state, and no manual phase juggling is needed.

## Scope
1. Teacher PASS/FAIL verdicts always update router state.
2. The plan phase has a fallback when the Plan agent type is absent, or a documented trivial-task path.
3. Router state is kept per track label rather than one state per session (issue acceptance 5).
4. Existing router and agent-gate test thresholds are not weakened.

## Out of scope
Pushing engine commits (teacher only), settings.json changes (human-in-command), and cutover to production routing (needs explicit human approval).

## Done when
All plan phases are checked, the Teacher grades each phase PASS, and the issue's own "Done when" holds.
