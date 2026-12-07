# Plan: Status glyph tracker (conductor-engine#30)

Blocked until conductor-engine#27 lands per-track state. Open product questions in the issue go to the human before Phase 2.

## Phase 1: Decisions
- [ ] Task: Human answers the issue's open questions (repo scope, Jira glyph policy, on-track glyph)
- [ ] Task: ADR for the glyph and label scheme if it is hard to reverse

## Phase 2: Script
- [ ] Task: Write tests for glyph precedence, idempotence and title preservation
- [ ] Task: Implement the dry-run script reading router state, track metadata and gh data
- [ ] Task: Teacher grade for Phase 2

## Phase 3: Hook and docs
- [ ] Task: Report-mode hook script (read-only), with a test
- [ ] Task: Docs: workflow usage and an adoption step for the submodule bump
- [ ] Task: Teacher final audit, then human approves wiring the hook
