# infra: Raise TTM GTT limit for concurrent Qwen3.6 + gemma-4 on Strix Halo

Issue: [jonathanhfmills/jonathanhfmills#5](https://github.com/jonathanhfmills/jonathanhfmills/issues/5)

> Stub scaffolded by track-sync. Run /conductor:conductor-new-track to write the real spec.

## Issue body

## Problem
With Qwen3.6-35B-A3B and gemma-4-26B-A4B both loaded (full GPU offload, Vulkan backend), GTT is about 98% full (32.56 of 33.33 GB). The default `ttm.pages_limit` is 8136581 pages (about 33.3 GB), roughly half of the 64 GB of RAM. A large prompt or extra KV allocation could fail.

Context: partial offload (27 of N layers) gave 54 tokens/s on Qwen3.6 with attention ops split across CPU and Vulkan. Full offload gave 90 tokens/s.

## Plan
1. Add to `/etc/default/limine`:
   `KERNEL_CMDLINE[default]+="ttm.pages_limit=11534336"`
2. Run `sudo limine-update`, then reboot.
3. Reload both models in LM Studio.

This gives a GTT cap of about 44 GB and leaves about 18 GiB for the OS and desktop session.

## Verify
- `cat /sys/module/ttm/parameters/pages_limit` prints 11534336
- `cat /sys/class/drm/card*/device/mem_info_gtt_total` is about 47.2 GB

## Follow-ups
- Turn `mlock` off for both models, so memory spikes swap instead of triggering OOM kills.
- Set the Qwen3.6 TTL to a long value (currently 15 min) so both models stay resident.
- Set the CPU governor to `performance` (currently `powersave`).
- If swap climbs after the change, reduce Qwen3.6 context (currently 262144) before raising the cap.

## Rollback
If boot fails, select the Limine `fallback` entry, press `e`, and remove the `ttm.pages_limit` argument.
