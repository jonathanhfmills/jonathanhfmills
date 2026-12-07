# Plan: Migrate LM Studio to llama.cpp + llama-swap

## Phase 1: Spike and measure

- [x] Task: Write failing acceptance checks as a script (`scripts/check-inference.sh`): endpoint answers, per-model request, failover timeout
    - [x] Define expected models and timeout as flags, no hardcoded hosts
- [ ] Task: Build or install llama.cpp (ROCm and Vulkan) and llama-swap on Strix Halo (Vulkan + llama-swap done; ROCm GPU use untested)
    - [x] Record versions and build flags (spike-results.md)
    - [ ] Verify ROCm build drives the GPU
- [ ] Task: Test Gemma4-12b with MTP on each backend; record result or blocker
- [x] Task: Spike router: llama-swap peers versus LiteLLM (`enable_pre_call_checks`, timeouts, retries, cooldown)
    - [x] Record which gives failover when the remote node is down
- [ ] Task: Measure memory, cold-load and tokens/s per model on Strix Halo and the 9070 XT; check GTT against issue #5
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 2: Decide and document

- [x] Task: Write ADR 0009 (router choice, node roles, laptop as future node) and amend ADR 0007 for the `lms` account
- [x] Task: Update `docs/adr/index` and `docs/adr/AGENTS.md`
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 3: Implement Strix Halo

- [ ] Task: Add `config/llama-swap/` config and `config/systemd/` units (`llama-server`, `llama-swap`) reusing the `lms` sandbox
- [ ] Task: Add `make` targets to the root `Makefile`; update `make help`
- [ ] Task: Run `scripts/check-inference.sh` against Strix Halo until it passes
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 4: Windows node and failover

- [ ] Task: Document and script the Windows `llama-server` setup (Tailscale-bound, gemma4-12b + embeddings)
- [ ] Task: Wire the chosen router; run the failover test with the Windows server stopped
- [ ] Task: Point OpenClaw and Hermes `baseUrl` at the new endpoint; verify responses
- [ ] Task: Disable (do not delete) `lms-server.service`
- [ ] Task: Phase Verification & Checkpoint (Refer to workflow.md)
