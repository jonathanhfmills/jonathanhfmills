# Specification: Cosmo & Wanda Cognitive Orchestration

## Overview

This track adds the architecture described in issue #1 to `src/Cosmo-and-Wanda` by evolving the existing OpenClaw Wanda triad. The architecture has four agents (Orchestrator, Wanda, Cosmo, Apollo), a deterministic Triad Gateway, a Pydantic GO/NO-GO state machine, SSE telemetry, and a Flutter Material 3 console.

Governing rule: evolve existing code and add no parallel structure.

### Role mapping

| Role | Existing directory | Notes |
|------|--------------------|-------|
| Orchestrator | `agents/0-student` | |
| Wanda | `agents/1-feelings` | English |
| Cosmo | `agents/2-logic` | Simplified Chinese (zh-Hans) |
| Apollo | `agents/3-action` | Sole writer |

### Path resolutions

The issue text uses paths that do not match the repository. These resolutions apply throughout the track.

- **Gateway package.** A new Python package `triad/` is created. `gateway/` is not used because it is the OpenClaw container build context. Issue paths of the form `gateway/X` map to `triad/X`.
- **Dispatch server.** `dispatch_server.py` becomes a thin uvicorn launcher for `triad.main:app`. It keeps port 8091, hmac bearer auth, and the legacy `/dispatch`, `/triad`, and `/refine` routes, and adds `/api/v1/*`.
- **Verdict logic.** Verdict and signature logic moves from `agents/0-student/workflows/triad.py` into `triad/engine/state_machine.py`. `triad.py` then calls the engine.
- **Agent modules.** Issue paths of the form `agents/<name>/*.py` map to `triad/agents/{wanda,cosmo,apollo,common}/`. Role directories are not valid module names and are mounted as `/agent`.
- **Agent prose.** Prose stays in the role directories: the Cosmo SOUL is `agents/2-logic/SOUL.md`, evolved; the Wanda prompt is `agents/1-feelings/prompts/wanda_system.prompt`; compiled skills live at `agents/<n>-<role>/skills/<name>/SKILL.md`.
- **Memory.** The existing `agents/<n>-<role>/lucid.db` stores are kept. The ledger lives at `var/adjudication_ledger.db` (gitignored), with code in `triad/db/adjudication_ledger.py`.
- **Infrastructure.** `infra/` maps to the existing `host/` directory: `host/systemd`, `host/scripts`, and `host/security/allowlists.json`.
- **Runtime homes.** `~/agents/{wanda,cosmo,apollo}` are runtime homes with mode 0700. Each contains `workspace/` (writable only for Apollo) and an `agent` symlink to the repository role directory. The root is set by `CW_AGENT_HOME`.
- **Console.** `console/` maps to `app/` (wanda_app). `main.dart` is split into `lib/services` and `lib/widgets`.

## Functional Requirements

### Infrastructure

- systemd units for three llama-servers on ports 8081 to 8083, each with `-c 131072`. Wanda uses an F16 KV cache with `-np 1`; Cosmo and Apollo use a Q8_0 KV cache.
- An embedding server on port 8084.
- A scaffold script for the runtime homes.
- Per-agent binary allowlists.

### Gateway

- `POST /api/v1/orchestrate`.
- Unbuffered `GET /api/v1/telemetry/stream` served as `text/event-stream`.
- Pydantic v2 models `ResonancePayload`, `InspectionPayload`, and `AdjudicationVerdict` (verdict is `Literal["GO", "NO-GO"]`, plus `reasoning` and `strike_count`).
- A phase state machine covering phases 1 to 5, with a strike counter capped at 3.
- `DepthViolationError` when agent depth exceeds 1 (header `X-Agent-Depth`, env `CW_AGENT_DEPTH`).
- Student-to-Teacher fallback. A student that returns NO-GO or raises ResonanceError/httpx.HTTPError on a role is re-run once on the LM Studio teacher (Cosmo role: Qwen 27B-class, Wanda role: Gemma 31B-class); the teacher stance replaces the student stance, and a teacher NO-GO, error or unreachable endpoint is a NO-GO that costs a strike. Enabled only when `CW_TEACHER_URL`, `CW_TEACHER_COSMO_MODEL` and `CW_TEACHER_WANDA_MODEL` are all set (optional `CW_TEACHER_API_KEY`, `CW_TEACHER_TIMEOUT`); URL and model IDs are env only.

### Agents

- **Wanda:** a zh-Hans pipeline that emits `EVENT_WANDA_RESONANCE_START` and `EVENT_WANDA_TRANSLATION_COMPLETE`.
- **Cosmo:** a read-only AST inspector and a negotiation protocol that produces spec and plan drafts and a verdict.
- **Plugins:** `antigravity_wrapper` and `codex_wrapper` (the latter reuses `worker/codex`).

### Conductor drives every scale

- Conductor is the driver at every scale. The macro track plans the task; each seat turn (1-feelings Wanda, 2-logic Cosmo, 3-action Apollo) is a micro-track at `var/tracks/<task_id>/<n>-<role>/a<attempt>/{spec.md,plan.md,metadata.json}` (gitignored), written only by the orchestrator.
- ADK (`AdkMicroRunner`, optional `adk` dependency group) is the runner inside a track step and never writes track files. A `MicroRunner` protocol keeps the core free of google imports; `LlamaClient` remains the default runner.
- Acceptance: metadata moves new, in_progress, pass|fail and records student then teacher tier, stance, reason, macro GO|NO-GO and strike; plan checkboxes are `[~]` while running, `[x]` only after macro adjudication stamps the turn GO; a NO-GO turn stays `[ ]` with status fail, `[!]` on quarantine; strikes are counted only at macro level; no api key appears in any file; with no store configured nothing is written.

### Conductor bridge and memory

- `conductor_bridge`: the `newTrack` step is a joint effort of Wanda and Cosmo. `implement` and `review` are Apollo-only and run inside its workspace.
- `track_quantizer` writes caveman entries to every agent's Lucid store.
- `query_memory(agent_id, query, limit=5)` and the adjudication ledger.

### Quarantine and Skill Compilation

At 3 strikes the system:

1. Quarantines the task.
2. Raises an SSE and CLI alert.
3. Runs the plain-Python skill compiler (plain Python in `triad/learning`, not ADK). Its `TokenEconomizer` stages a candidate after 3 confirmations and prunes contradictions, then writes `SKILL.md`.

### Console

A Flutter Material 3 console with:

- Stream panes.
- A status bar showing model, VRAM, and strikes (0/3).
- An Apollo approval gate whose Approve and Deny buttons post to `/api/v1/approvals`.
- A track drawer.
- SSE consumption through `fetch_client`.

## Non-Functional Requirements

- Python 3.12; `mypy --strict` over `triad/`, root `*.py`, `triad.py`, and `tests/`.
- Implementation notes: the project env is `.venv-triad` (`UV_PROJECT_ENVIRONMENT`, exported by `check.sh`); the legacy `.venv` stays Python 3.11 (used by stack scripts such as start_gateway/dispatch/wanda-up) and must never be rebuilt: plain `uv run` clobbers it, so always set `UV_PROJECT_ENVIRONMENT=.venv-triad`; `.venv-triad` is the project env. `check.sh` runs mypy twice because `agents/0-student/workflows/triad.py` is module `triad`, which collides with the `triad/` package.
- Deterministic behavior: no model-improvised tool mutations.
- Wanda and Cosmo make no writes, enforced by the allowlist and by tests.
- Secrets live only in `.env`.
- Commits use the `tag: Description` format with no footer (orchestrator ADR 0002).

## Acceptance Criteria

- Every acceptance criterion from the 10 sub-issues of issue #1 is met, using the path mapping above.
- The pytest happy, escalation, and quarantine paths are green against the mock llama server.
- `flutter build web --wasm` succeeds.
- The legacy `/triad` flow still works.

## Out of Scope

- Downloading or tuning model weights.
- Cloudflare or Caddy domain changes.
- Android release build (debug only).
- Replacing NullClaw or OpenSandbox.

## Risks and Open Items for a Human

1. **GGUF paths and VRAM.** Paths are needed for Gemma 4 26B-A4B, Qwen 3.6 35B-A3B, GPT-OSS 20B, and EmbeddingGemma. Three 128k servers likely exceed VRAM. Decide between always-on and hot-swap, and confirm port 8084.
2. **LM Studio teacher.** Needed: the LM Studio base URL (`CW_TEACHER_URL`), the loaded model IDs (`CW_TEACHER_COSMO_MODEL` for a Qwen 27B-class model, `CW_TEACHER_WANDA_MODEL` for a Gemma 31B-class model), context length and GPU offload that fit next to the student servers, a load strategy (both resident or JIT/hot-swap), and the API key if LM Studio auth is on (`CW_TEACHER_API_KEY`). Unverified against a real LM Studio instance.
3. **free-antigravity-cli.** Source, install, and auth are unknown. The wrapper ships behind an interface with a stub.
4. **Conductor headless command.** Conductor has no standalone CLI. The bridge shells out to a configurable `CONDUCTOR_CMD`; the headless command needs confirming.
5. **TokenEconomizer.** No upstream was found, so it is built in-repo. Please confirm.
6. **Hardware-dependent steps.** Enabling units and the health check need hardware, so Phase 1 verifies unit files only. Back up the existing `lucid.db` before Phase 6.
7. **Port 8091.** It is replaced by the FastAPI app. Retest the live gateway sandbox.
