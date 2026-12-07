# New skill: /debate — multi-agent adversarial debate at orchestrator/skills/

Issue: [HellFireAE/git-orchestrator#2](https://github.com/HellFireAE/git-orchestrator/issues/2)

> Stub scaffolded by track-sync. Run /conductor:conductor-new-track to write the real spec.

## Issue body

## Summary

Create a `/debate` skill at `/home/jon/userspace/src/orchestrator/skills/` that runs a multi-agent adversarial session. Variant of `/grill-with-docs` with parallel debating agents, each reading only their designated AI file. Main Claude thread orchestrates.

## Context

- Depends on **Issue #1** (holistic-ai refactor) — independent AI agent files must exist before debate can run
- Agent file ownership (ADR 0007): CLAUDE.md → Claude, GEMINI.md → Gemini, AGENTS.md → Codex, QWEN.md → Qwen
- Debate enforces epistemic separation: no agent sees another's context before committing their position

## Architecture

```
/debate trigger (on demand)
       ↓
Claude (logic debater)   reads CLAUDE.md  ──┐
Gemini (feelings debater) reads GEMINI.md  ─┤  parallel round 1
                                             ↓
       Qwen (observer)   reads QWEN.md  →  synthesizes
                                             ↓
       Orchestrator (main Claude thread)  →  concludes
```

## Skill Location

`/home/jon/userspace/src/orchestrator/skills/debate/SKILL.md`

## Debate Flow

### Round 1 — Parallel Arguments (no shared context)
- Spawn Claude agent with CLAUDE.md as sole context → argues from logic/code
- Spawn Gemini agent with GEMINI.md as sole context → argues from feelings/documentation
- Both run simultaneously; neither sees the other's output before committing

### Round 2 — Observer Synthesis
- Qwen (observer) reads QWEN.md (comprehensive view) + both Round 1 arguments
- Synthesizes: where do logic and feelings align? Where do they conflict?

### Round 3 — Orchestrator Conclusion
- Main Claude thread reads synthesis + full QWEN.md
- Concludes: decision, rationale, next action

## Role → Provider Mapping

| Role | Default provider | File read |
|------|-----------------|-----------|
| Logic Debater | Claude | CLAUDE.md |
| Feelings Debater | Gemini | GEMINI.md |
| Observer | Qwen | QWEN.md |
| Orchestrator | Claude (main thread) | synthesis |

All roles replaceable by local models — skill uses role variables, not hardcoded provider names.

## Triage Interview (upfront)

```
Debate topic? [describe the decision or plan]
Logic worker? [claude]
Feelings worker? [gemini]
Observer worker? [qwen]
```

## Relationship to grill-with-docs

`/debate` is `/grill-with-docs` with multi-agent execution. Same outcome (shared understanding, domain doc updates, GitHub Issues). Different mechanism: adversarial agents replace single-thread grilling. Both skills live in `orchestrator/skills/`.

## HITL Classification

- Triage interview: `[HITLFE]`
- Agent spawning + debate rounds: `[HOOTL]`
- Final conclusion surfaced to human: `[HITLFE]`

## Acceptance Criteria

- [ ] SKILL.md created at `orchestrator/skills/debate/SKILL.md`
- [ ] Round 1 agents run in parallel with no shared context
- [ ] Observer synthesizes from comprehensive QWEN.md view
- [ ] Orchestrator (main thread) concludes
- [ ] Role variables used throughout (not hardcoded providers)
- [ ] Closing protoco
