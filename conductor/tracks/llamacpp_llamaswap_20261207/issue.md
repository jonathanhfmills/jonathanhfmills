Title: infra: Migrate LM Studio to llama.cpp + llama-swap (Gemma4-12b MTP, multi-node)

Problem: Inference runs on LM Studio (config/systemd/lms-server.service, ADR 0007). It cannot run Gemma4-12b with MTP and gives no deterministic control over which node serves which model. Three machines are involved and only one is always up.

Nodes: Strix Halo (CachyOS, 64 GB, always on, hosts router); Windows PC (32 GB DDR4, 16 GB 9070 XT, opportunistic); company laptop (RTX 4000 Ada, future node only).

Goal: llama.cpp llama-server behind llama-swap, router on Strix Halo as single endpoint. Prefer the 9070 XT when reachable, cold-load on Strix Halo when not.

Open: llama-swap peers versus LiteLLM; MTP on ROCm/Vulkan builds; measured memory, cold-load and tokens/s.

Related: #5. Track: llamacpp_llamaswap_20261207
