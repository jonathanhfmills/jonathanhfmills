# Spike results: llamacpp_llamaswap_20261207

Binaries live outside the repo in `~/.local/share/llama-spike/` (user-space, no sudo). Pinned versions, not "latest".

## Install (plan task: build or install llama.cpp and llama-swap)

| Component | Version | Source | sha256 of archive |
|-----------|---------|--------|-------------------|
| llama.cpp Vulkan | build 13043 (commit 6606b17dd) | ggml-org/llama.cpp `llama-b13043-bin-ubuntu-vulkan-x64.tar.gz` | 4345cc6eb7cfb0876c3270a38610a909e25d4ad70f1f1080a384516212a0d182 |
| llama.cpp ROCm | build 13043 | `llama-b13043-bin-ubuntu-rocm-10.0-x64.tar.gz` | 1a4bd1928e466605fea0eced8751748e5d13fd8cdee03e1ab372076ad199023a |
| llama-swap | v280 (acb9e0b) | mostlygeek/llama-swap `llama-swap_280_linux_amd64.tar.gz` | 6aa9d1b4bd0d650bf766aaf80ec8c1b8a96f334b7463ab71828ddd5207b7c9b8 |

- Vulkan `llama-server --version` runs; `ldd` shows no missing libraries. Vulkan device: AMD Radeon 8060S Graphics (RADV STRIX_HALO).
- ROCm `llama-server --version` runs and `ldd` shows no missing libraries. Whether it actually drives the GPU without system ROCm (`/opt/rocm` absent) is untested.
- Prebuilt Ubuntu binaries run on CachyOS; no source build needed so far.
- Build flags: none. All three components are prebuilt release binaries; nothing was compiled locally, so there are no local build flags to record.

## Acceptance check runs (`scripts/check-inference.sh`)

Failing run, closed port (no server):

```
$ bash scripts/check-inference.sh --url http://127.0.0.1:9 --model gemma4-12b --timeout 5
curl: (7) Failed to connect to 127.0.0.1:9 after 0 ms: Could not connect to server
FAIL gemma4-12b (timeout 5s)
exit=1
```

Passing run, local stub answering `POST /v1/chat/completions` with 200 and `{}` (stub is a throwaway Python http.server, not in the repo):

```
$ bash scripts/check-inference.sh --url http://127.0.0.1:18089 --model gemma4-12b
PASS gemma4-12b 0.0s
exit=0
```

Missing value for a last-position flag (`--url`, `--model`, `--timeout`) exits 2 with usage on stderr. This is not a real-endpoint pass: it only proves the script logic.

## MTP detection (Gemma4-12b)

- This build has `--spec-type` with a `draft-mtp` value, plus `--spec-draft-n-max` (default 3) and `--spec-draft-n-min`. The old `--draft-max/--draft-min` flags are removed.
- Not yet known: whether `gemma-4-12B-it-qat-UD-Q4_K_XL.gguf` carries the MTP heads or needs a separate draft model. A scan of the first 2 MB of the GGUF found no `mtp`/`nextn` strings, which is not conclusive.
- Next: run `llama-server -m <gguf> --spec-type draft-mtp` and read the load log; record tokens/s with and without it. Requires free GPU memory.

## Blocked

- Measurements (memory, cold-load, tokens/s, MTP speedup) need the GPU free. LM Studio GUI holds `:1234` and about 60 of 62 GB. Quitting it is a human action (it may be serving OpenClaw/Hermes right now).
- Windows node setup and the real failover test need access to `desktop-lq6aug2`.

## Router spike: llama-swap peers versus LiteLLM (stub backends, 2026-12-07)

Method: two throwaway Python stubs answering `/v1/chat/completions` (`windows` on :18101, `wanda` on :18102). Real backends are not involved, so this proves routing and failover logic only, not latency or load behavior.

| Router | Version | Windows stub up | Windows stub killed | Windows stub back |
|--------|---------|-----------------|---------------------|-------------------|
| llama-swap peers (`peers.windows.proxy`, model listed as a peer model) | v280 | routes to peer | **502** `peer proxy error: ... connection refused`; no fallback | not tested |
| LiteLLM, two `gemma4-12b` deployments with `order: 1` / `order: 2`, `enable_pre_call_checks: true`, `num_retries: 1`, `allowed_fails: 1`, `cooldown_time: 30`, per-deployment `timeout: 5` | `litellm[proxy]` via `uvx` | `windows` (order 1) | `wanda` (order 2), both requests | `windows` again after the 30 s cooldown |

Findings:
- llama-swap peers route by model id to one peer and do not fail over. A model cannot fall back to a local process when its peer is down.
- LiteLLM gives priority order, failover and recovery, as required.
- Decision input for ADR 0009: LiteLLM on wanda in front; wanda's llama-swap is the local backend (cold-load, ttl, one warm Qwen); the Windows `llama-server` is addressed directly by LiteLLM as the preferred `gemma4-12b` deployment, with wanda's llama-swap as the fallback deployment.
- LiteLLM refuses to start without `LITELLM_MASTER_KEY` (or a dangerous override). The spike used a throwaway key; production needs a real secret handled like `LM_API_TOKEN`.
- Gemma 4 returns its answer in `reasoning_content` with empty `content` when `max_tokens` is small (seen on the real Windows node). The router config must disable thinking or set a larger budget for that model; measure before choosing.
