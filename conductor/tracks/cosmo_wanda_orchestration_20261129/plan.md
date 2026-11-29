# Plan: Cosmo & Wanda Cognitive Orchestration

## Quality Gates

These replace the PHP/DDEV gates in `workflow.md`.

- `./check.sh` extended to cover `triad/` and `tests/`
- `uv run pytest`
- `shellcheck host/scripts/*.sh`
- `systemd-analyze verify host/systemd/*.service`
- `cd app && flutter analyze && flutter test`
- No secrets committed
- Docs updated

All code work happens in `src/Cosmo-and-Wanda`. Commit innermost-first there, then bump the submodule pointer in this repository.

## Phase 1: Scaffold

> Note (teacher audit): no phase has a completed checkpoint, so every task done so far is marked [~] (implemented, awaiting phase verification); SHAs kept inline. Audit fixes: 93c47cf, df2f244, 886dc1d (in Cosmo-and-Wanda).

- [~] Task: Add `pyproject.toml` (uv) with fastapi, uvicorn, httpx, pydantic, pytest, pytest-asyncio (296ff89; google-adk removed in 31dee2f and litellm in 13052a1, google-adk and litellm reinstated as the optional `adk` group in bb2cab1)
- [~] Task: Add `var/` to `.gitignore` (296ff89)
- [ ] Task: Add systemd units `host/systemd/llama-{wanda,cosmo,apollo,embed}.service`
    - [ ] Take model paths and binary from an EnvironmentFile
- [ ] Task: Add `host/security/allowlists.json` with a schema test
- [ ] Task: Add `host/scripts/scaffold_workspaces.sh` (0700 modes, symlinks, idempotent)
- [ ] Task: Add `host/scripts/health_check.sh`
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 2: Core Gateway

- [~] Task: Add `tests/mocks/mock_llama_server.py` (OpenAI-compatible, plus `/health`) (7fe67a6)
- [~] Task: Write tests first: `tests/test_state_machine.py` and schema tests (1abef5d)
- [~] Task: Implement `triad/schemas/adjudication.py` (1abef5d)
- [~] Task: Implement `triad/engine/state_machine.py` (1abef5d)
- [~] Task: Implement `triad/events.py` (async bus) (3db4989)
- [~] Task: Implement `triad/routers/{orchestrate,telemetry}.py` and `triad/main.py` (45aa583; POST /orchestrate returns 202 + task_id, runs run_task in background, exceptions close the stream as EVENT_TASK_QUARANTINED; telemetry SSE; deps_from_env: StubExecutor, QuarantineManager (df2f244), SkillCompiler only if CW_SKILLS_DIR; no dispatch_server parity yet)
- [ ] Task: Port `dispatch_server.py` to FastAPI
    - [ ] Add legacy route parity tests
- [ ] Task: Switch `triad.py` to call the engine
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 3: Plugins and Depth Guard

- [ ] Task: Write `tests/plugins/test_depth_guard.py` first
- [ ] Task: Implement `triad/guards/depth_guard.py`
- [ ] Task: Implement `triad/plugins/{antigravity,codex}_wrapper.py`
- [~] Task: Implement `triad/engine/fallback.py` (Student-to-Teacher, VRAM probe hook) (d10e175; escalation only, VRAM probe hook pending)
- [~] Task: LM Studio teacher client (d10e175; LlamaClient bearer key, teacher_from_env, unverified against real LM Studio; CW_TEACHER_TIMEOUT parsing hardened, API key never in events, 4917496)
- [~] Task: MicroRunner protocol + micro-track store (fc29d14, c9818b2, ffd2201; orchestrator writes a track per seat turn under var/tracks when Deps.tracks is set)
- [~] Task: ADK micro-runner (adk group) (bb2cab1, 5248e6c, e24aefe; AdkMicroRunner not yet the default, unverified against live llama.cpp and LM Studio)
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 4: Wanda

- [~] Task: Write `tests/agents/test_wanda.py` first (zh-Hans structure checked via CJK ratio) (fddc9b1)
- [ ] Task: Add the prompt file `agents/1-feelings/prompts/wanda_system.prompt`
- [~] Task: Implement `triad/agents/wanda/harness.py` and `triad/agents/wanda/translators/zh_hans_pipeline.py` (fddc9b1; stub harness, no prompt file; Wanda NO-GO reason carried by 9ed4806)
- [~] Task: Emit the Wanda events (fddc9b1)
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 5: Cosmo

- [~] Task: Write `tests/agents/test_cosmo.py` first (fddc9b1), including a no-mutation filesystem-snapshot test
- [ ] Task: Update `agents/2-logic/SOUL.md`
- [~] Task: Implement `triad/agents/cosmo/{harness,inspectors/readonly_ast,protocols/negotiation}.py` (fddc9b1; no negotiation protocol)
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 6: Memory

- [ ] Task: Back up the existing `lucid.db`, then read its schema and record it
- [ ] Task: Write `tests/memory/test_lucid_store.py` first, with a fake embedder
- [ ] Task: Implement `triad/agents/common/{lucid_store,embeddings}.py`
- [ ] Task: Implement `triad/db/adjudication_ledger.py`
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 7: Conductor Bridge and GC

- [ ] Task: Write `tests/engine/test_conductor_bridge.py` first, with a fake `CONDUCTOR_CMD`
- [ ] Task: Implement `triad/engine/conductor_bridge.py`
- [ ] Task: Implement `triad/gc/track_quantizer.py`
- [ ] Task: Implement `triad/agents/common/lucid_memory_writer.py`
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 8: Quarantine and Skill Compilation

- [~] Task: Write `tests/learning/test_skill_compiler.py` first, simulating 3 strikes (63f3bd7)
- [~] Task: Implement `triad/engine/quarantine_manager.py` (9f3daad, dc1aaf8; records per-verdict tiers, c51c075)
- [~] Task: Implement `triad/learning/{token_economizer,compiler}.py` (63f3bd7)
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 9: Console (app/)

- [ ] Task: Write widget tests first (SSE parser, approval gate, drawer)
- [ ] Task: Add the `fetch_client` dependency
- [ ] Task: Implement `lib/services/sse_client.dart`
- [ ] Task: Implement `lib/widgets/{agent_status_bar,narration_pane,approval_gate,track_drawer}.dart`
- [ ] Task: Verify `flutter build web --wasm` and `flutter build linux`
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 10: End-to-End

- [~] Task: Add `pytest.ini` (296ff89; config lives in pyproject.toml, not pytest.ini)
- [~] Task: Add `tests/e2e/test_{happy_path,escalation,quarantine_e2e}.py` (45aa583, fdd4e20, dc1aaf8)
- [ ] Task: Add `ci.sh` chaining all gates
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Human Review

