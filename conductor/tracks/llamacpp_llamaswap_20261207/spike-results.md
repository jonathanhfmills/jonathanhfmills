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

## MTP detection (Gemma4-12b)

- This build has `--spec-type` with a `draft-mtp` value, plus `--spec-draft-n-max` (default 3) and `--spec-draft-n-min`. The old `--draft-max/--draft-min` flags are removed.
- Not yet known: whether `gemma-4-12B-it-qat-UD-Q4_K_XL.gguf` carries the MTP heads or needs a separate draft model. A scan of the first 2 MB of the GGUF found no `mtp`/`nextn` strings, which is not conclusive.
- Next: run `llama-server -m <gguf> --spec-type draft-mtp` and read the load log; record tokens/s with and without it. Requires free GPU memory.

## Blocked

- Measurements (memory, cold-load, tokens/s, MTP speedup) need the GPU free. LM Studio GUI holds `:1234` and about 60 of 62 GB. Quitting it is a human action (it may be serving OpenClaw/Hermes right now).
- Windows node setup and the real failover test need access to `desktop-lq6aug2`.
