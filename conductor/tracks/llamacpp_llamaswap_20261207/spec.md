# Specification: Migrate LM Studio to llama.cpp + llama-swap (Gemma4-12b MTP, multi-node)

## Context

Source issue: pending. `gh issue create` was refused (the active `GITHUB_TOKEN` PAT lacks issue-write); the text to file is in `issue.md` beside this spec. Related: jonathanhfmills/jonathanhfmills#5 (GTT limit for concurrent models on Strix Halo). Inference runs on LM Studio today (`config/systemd/lms-server.service`, ADR 0007). LM Studio cannot run Gemma4-12b with MTP and gives no deterministic per-node model control.

## Decisions

- 2026-12-07: type is infra; the user confirmed it.
- 2026-12-07: Strix Halo is the only guaranteed-up node, so the router lives there and every model must be servable from it alone. The Windows 9070 XT PC is opportunistic (games, sleep); the company RTX 4000 Ada laptop is a future node, documented and not deployed.
- 2026-12-07: router choice settled by the Phase 1 spike: LiteLLM on wanda in front for priority and failover, llama-swap on wanda as the local backend, the Windows `llama-server` direct. llama-swap peers do not fail over. See ADR 0009.
- 2026-12-07: `lms-server.service` stays installed but disabled until llama-swap is verified, so rollback is re-enabling the unit. Removal is a follow-up.
- 2026-12-07: the user delegated remaining calls to the charter; units, configs and `make` targets follow ADR 0007 (root `config/` and `Makefile`).
- 2026-12-07: all model names, memory, cold-load and latency figures from the pasted advice are unverified; each is a measurement task, not an assumption.

## Overview

Replace LM Studio with llama.cpp `llama-server` processes behind `llama-swap`. A router on Strix Halo is the single endpoint for OpenClaw and Hermes. llama.cpp has no native multi-node failover, so the router provides it: prefer the 9070 XT node when reachable, cold-load on Strix Halo when not. Gemma4-12b runs with MTP where the build supports it.

## Functional Requirements

- Strix Halo runs `llama-server` and `llama-swap` as systemd units under the `lms` account (GPU access stays confined to it, per ADR 0007), with a `ttl` for cold-loaded models and the warm Qwen sparse model resident.
- The Windows PC runs `llama-server` for gemma4-12b and an embedding model, bound to its Tailscale address. The router treats it as optional.
- With the Windows PC unreachable, every model request still succeeds from Strix Halo within a stated timeout.
- Gemma4-12b MTP works on at least one backend (ROCm or Vulkan) on Strix Halo, or the spec records why not.
- One OpenAI-compatible endpoint serves OpenClaw and Hermes; their `baseUrl` moves from `http://127.0.0.1:1234` to it.
- Configs live under `config/`, with `make` targets in the root `Makefile` (`make help` lists them).
- A new ADR records the router decision and amends ADR 0007 where `lms` runs llama.cpp instead of LM Studio.
- The laptop node is documented in the ADR and config layout only.

## Non-Functional Requirements

- Router and node ports bind to loopback or the tailnet only, never a public interface.
- The `lms` sandbox in the current unit (no `/home/jon`, no sudo, GPU via group membership) carries over.
- GTT headroom on Strix Halo is checked against issue #5 before running two large models together.

## Acceptance Criteria

- Measured table per model and node: memory, cold-load time, tokens/s. No unmeasured figure in docs.
- Failover test: stop the Windows `llama-server`; a gemma4-12b request returns from Strix Halo within the stated timeout.
- MTP test: Gemma4-12b runs with MTP and the speedup is recorded, or the blocker is recorded.
- `make` target installs and enables the Strix Halo units; `lms-server.service` is disabled, not deleted.
- ADR merged; OpenClaw and Hermes configs point at the new endpoint and respond.

## Out of Scope

- Deploying anything on the company laptop, NemoClaw or NemoHermes.
- Removing `lms-server.service` (follow-up after verification).
- Splitting one model across machines with the llama.cpp RPC backend.
- TTS/STT on `desktop` (unchanged, ADR 0007).
