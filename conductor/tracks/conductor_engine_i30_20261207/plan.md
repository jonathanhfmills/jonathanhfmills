# Plan: private issue (HellFireAE/conductor-engine#30)

Blocked by conductor-engine#27. Deferred items: see issue #30.

## Phase 1: Decisions
- [x] Task: Human answers the open questions in issue #30. (Answered 2026-12-08; decisions recorded on the issue.)
- [x] Task: Human confirmed the glyph on every issue (2026-12-08); requirement: issues stay current, automate idle/status refresh through the router and compas hooks instead of a manual call
- [x] Task: ADR if the issue requires one. Not required: the issue asks for an ADR only if the glyph and label scheme is hard to reverse, and it is not (glyph titles rewrite via gh issue edit; status:* labels rename or delete via the API; nothing applied yet). cli: unavailable(codex timeout).
- [ ] Task: Gate note: Phase 2 does not start until the human answers and #27 has merged

## Phase 2: Script
- [ ] Task: Write failing tests for the rules in issue #30
- [ ] Task: Implement the script per issue #30
- [ ] Task: Teacher grade for Phase 2

## Phase 3: Hook and docs
- [ ] Task: Write failing tests, then implement the hook per issue #30
- [ ] Task: Automate status and glyph refresh through the router and compas hooks so no manual call is needed (see human reply on issue #30)
- [ ] Task: Teacher grade for Phase 3 hook
- [ ] Task: Docs as required by the issue
- [ ] Task: Teacher final audit, then human approves wiring the hook
