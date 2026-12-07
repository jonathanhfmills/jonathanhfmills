# Replace LM Studio with llama.cpp and llama-swap per node, with LiteLLM on wanda for priority and failover

## Status
Accepted

## Context
LM Studio on wanda is the single inference endpoint for OpenClaw and Hermes (ADR 0007, `lms` account). It holds most of the 64 GB unified memory with one warm Qwen model, so any second model competes with it. The inference estate is growing to three nodes:

- **wanda** (Strix Halo, 64 GB, always on): the only guaranteed-up node.
- **Windows PC** `desktop-lq6aug2` (9070 XT 16 GB, reachable over Tailscale): opportunistic, because it sleeps and is used for other work. It already runs `llama-server` for `gemma4-12b` and embeddings.
- **Company laptop** (RTX 4000 Ada mobile): future, role undecided.

Two requirements drive the router choice:
1. Prefer the other computers for the models they can serve, so wanda's main model stays loaded and focused on its own work.
2. If the Windows PC is down, the same request must still be served through wanda.

A spike on stub backends (`conductor/tracks/llamacpp_llamaswap_20261207/spike-results.md`, 2026-12-07) found:
- llama-swap v280 `peers:` route a model id to one peer. A peer model that collides with a local model is skipped, and a dead peer returns `502 connection refused` with no fallback.
- LiteLLM with two deployments of one model name (`order: 1` and `order: 2`), `enable_pre_call_checks: true`, `num_retries: 1`, `allowed_fails: 1`, `cooldown_time: 30` and a per-deployment `timeout` served from the preferred node, moved to the other node when the preferred one was killed, and returned to the preferred node after the cooldown.

## Decision
- Every node runs plain llama.cpp `llama-server`. wanda runs it under **llama-swap** (cold-load, ttl, one warm Qwen sparse model, other models on demand). The Windows PC runs `llama-server` directly (no llama-swap), bound to its Tailscale address.
- **LiteLLM runs on wanda** as the single endpoint for OpenClaw and Hermes. For each model that more than one node can serve (initially `gemma4-12b` and the embedding model) it lists the remote node as `order: 1` and wanda's llama-swap as `order: 2`. Models only wanda serves (the Qwen main model) list wanda only.
- LiteLLM's `enable_pre_call_checks` is required for `order` to apply. Per-deployment timeouts, retries and cooldown are set so a sleeping Windows PC costs one short timeout, not a hang.
- The Windows `llama-server` is reachable only from wanda's tailnet address. A Tailscale ACL is the real control, because Tailscale's own inbound firewall rules allow any tailnet peer.
- wanda's llama-swap and LiteLLM bind to loopback or the tailnet address only, never a public interface. LiteLLM needs a real `LITELLM_MASTER_KEY`, handled like `LM_API_TOKEN`.
- The `lms` account from ADR 0007 keeps its role as the sole GPU-device holder and runs `llama-server` and llama-swap instead of LM Studio. The LiteLLM service needs no GPU access and runs as its own unprivileged account or as `wanda`, to be settled in the config task.
- The laptop is added later as another `order` entry. No design change is needed.
- LM Studio is disabled, not deleted, at cutover, so rollback is one service switch.

## Considered Options
- **llama-swap `peers:` alone**: rejected, no failover for a down peer (spike result).
- **OpenClaw's own `modelFallback` chain only**: rejected as the main mechanism. It lives in one client, so Hermes and any later client would each need their own copy, and the fallback would be a different model rather than the same model on wanda.
- **LiteLLM only, no llama-swap on wanda**: rejected. llama-swap provides the on-demand load and ttl unload that let one Strix Halo serve several models in 64 GB.
- **llama-swap on every node**: rejected for the Windows PC. It adds a process to the opportunistic node for no routing benefit, since LiteLLM already chooses the node.
- **Keep LM Studio**: rejected by the migration goal (MTP and flag control, one runtime on all nodes, no GUI process holding the GPU).

## Consequences
- One more service (LiteLLM) and one more secret on wanda. LiteLLM becomes the single point of failure for inference clients; wanda is already the single always-on node, so this adds a failure domain but no new host.
- When the Windows PC is down, `gemma4-12b` loads on wanda through llama-swap and may evict the warm Qwen model, because 64 GB is shared. This is the cost of fallback and must be measured in Phase 1 (memory, cold-load, tokens/s per model on each node). If the eviction is unacceptable, the fallback model on wanda must be smaller or the fallback removed for that model.
- Model names exposed by LiteLLM are the contract for OpenClaw and Hermes, so `gateway/openclaw.json` model ids in Cosmo-and-Wanda change at cutover.
- Gemma 4 can put its answer in `reasoning_content` and leave `content` empty at low `max_tokens`. The router and client config must disable thinking for that model or set a larger budget; measure before choosing.
- A Tailscale ACL limiting the Windows node's ports to wanda is a manual, owner-only step and is not enforced by this repo.
- ADR 0007 is amended, not rewritten: where it says the `lms` account runs LM Studio, read llama.cpp `llama-server` under llama-swap.
