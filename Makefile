.PHONY: add-repo-steps help gateway-accounts gateway-acls openclaw-gateway hermes-gateway cosmo-cli-config lms-cli lms-server desktop-tts desktop-stt gateways llama-install llama-models llama-swap-config llama-swap router-account litellm-install llama-enable llama-check track-sync track-sync-check check-seeds seed-charter seed-charter-apply seed-charter-project seed-charter-project-apply hooks-verify verify bootstrap scan-identity scan-secrets claude-remote-control-install claude-remote-control-disable

.DEFAULT_GOAL := gateways

SHELL := /bin/bash
USERSPACE_ROOT := $(CURDIR)
HERMES_ROOT := $(USERSPACE_ROOT)/src/HellFireAE

# -- Inference stack (llama.cpp + llama-swap + LiteLLM), see docs/adr/0009 --------
LLAMA_SPIKE ?= $(HOME)/.local/share/llama-spike
MODELS_SRC ?= $(HOME)/.lmstudio/models/unsloth
# Pinned litellm version, validated in the track's spike (spike-results.md).
LITELLM_VERSION ?= 1.112.3
LLAMA_BUILD := llama-b13043
LLAMA_MODELS := Qwen4-35B-A3B-GGUF gemma-4-12B-it-qat-GGUF gpt-oss-safeguard-20b-GGUF embeddinggemma-2-GGUF
LITELLM_ENV := /home/router/.config/litellm/env
EMBED_MODEL ?= text-embedding-embeddinggemma-2

help:
	@echo "Usage: make <target>"
	@echo ""
	@echo "userspace-root dotfiles: account/GPU/gateway provisioning that spans the"
	@echo "whole orchestrator tree. Workspace-level (Hermes Operator) dev tooling"
	@echo "lives in src/HellFireAE/Makefile instead -- see docs/adr/0007."
	@echo ""
	@echo "Gateways (run on wanda-box: 13600K, 32GB DDR4, AMD 9070 XT)"
	@echo "  gateway-accounts  Create/rename wanda, cosmo, lms no-sudo system accounts"
	@echo "  gateway-acls      POSIX ACLs: wanda rwx userspace + r-x hermes; cosmo rwx hermes only"
	@echo "  openclaw-gateway  Install + enable wanda's openclaw-scoped gateway systemd unit"
	@echo "  hermes-gateway    Install + enable cosmo's hermes-scoped gateway systemd unit"
	@echo "  cosmo-cli-config  Seed cosmo's own ~/.claude, ~/.codex, ~/.gemini, ~/.qwen (isolated credentials, not jon's/wanda's)"
	@echo "  lms-cli           Install LM Studio headless CLI (lms) under the lms account"
	@echo "  lms-server        Install + enable lms's shared GPU inference server unit (LM Studio: chat/vision only)"
	@echo "  gateways          gateway-accounts + gateway-acls + openclaw-gateway + hermes-gateway + cosmo-cli-config + lms-server"
	@echo ""
	@echo "Inference (llama.cpp + llama-swap + LiteLLM, run on wanda)"
	@echo "  llama-install     Copy llama.cpp ($(LLAMA_BUILD), Vulkan) + llama-swap from LLAMA_SPIKE into /home/lms/llama"
	@echo "  llama-models      Copy the four GGUF model dirs from MODELS_SRC into /home/lms/models (disk check first)"
	@echo "  llama-swap-config Install config/llama-swap/config.yaml for lms and run llama-swap -validate"
	@echo "  llama-swap        Install llama-swap user unit for lms (NOT enabled)"
	@echo "  router-account    Create no-sudo, no-GPU 'router' account with linger (not part of gateways)"
	@echo "  litellm-install   venv + litellm[proxy]==LITELLM_VERSION, config, env (0600), unit for router (NOT enabled)"
	@echo "  llama-enable      Gated cutover: needs :1234 free + lms-server stopped + real key; enables llama-swap and litellm"
	@echo "  llama-check       scripts/check-inference.sh against 127.0.0.1:4000 (qwen4-35b-a3b, gemma4-12b, embedding)"
	@echo "  (none of these are part of 'gateways'; lms-server is never disabled here -- plan Phase 4)"
	@echo ""
	@echo "Charter seeds (ADR 0011)"
	@echo "  check-seeds         Scan config/{claude,codex,agy} charter fragments for secrets/personal paths, and fail if the shared Standing rules bullets in the three seat files differ"
	@echo "  seed-charter        check-seeds, then scripts/seed-charter.sh dry-run (shows merge, writes nothing)"
	@echo "  seed-charter-apply  check-seeds, then scripts/seed-charter.sh --apply (backs up live configs first)"
	@echo "  seed-charter-project        check-seeds, then seed-charter.sh --project dry-run (repo .claude/settings.json, writes nothing)"
	@echo "  seed-charter-project-apply  hooks-verify + check-seeds, then seed-charter.sh --project --apply (LIVE for project sessions; see ADR 0011 addendum)"
	@echo "  hooks-verify        Read-only: conductor/hooks resolves to conductor-engine/hooks, hook files bash -n, suite files present (runs no tests)"
	@echo "  verify              Read-only: every .gitmodules path present, at its pinned commit and clean, plus hooks-verify"
	@echo "  bootstrap           Fresh clone: init missing submodules, link the engine, then verify (refuses on any drifted or dirty checkout)"
	@echo "  scan-identity       Report tracked files that carry this checkout's owner identity (read-only; exits 1 on the owner's own checkout by design)"
	@echo "  scan-secrets        Report tracked files that contain credential-shaped text (read-only; exits 1 on a finding)"
	@echo "  add-repo-steps      Print the steps that add a repo as a submodule (read-only; usage: make add-repo-steps REPO_NAME=<name> REPO_URL=<url>)"
	@echo ""
	@echo "Media (run on desktop: i7-8700K, RTX 3080, separate machine from wanda-box)"
	@echo "  desktop-tts       faster-qwen3-tts, native CUDA"
	@echo "  desktop-stt       faster-whisper turbo via speaches, native CUDA"
	@echo ""
	@echo "Claude Remote Control (user unit; setup and boot steps in config/systemd/claude-remote-control.md)"
	@echo "  claude-remote-control-install  Install and enable the user unit (no sudo; backs up a differing unit first; does not restart)"
	@echo "  claude-remote-control-disable Disable and stop the user unit (keeps the unit file for one-command re-enable)"

# =============================================================================
# Gateways: wanda (openclaw), cosmo (hermes), lms (shared GPU inference).
# These three targets/accounts all belong on ONE machine -- wanda-box (13600K,
# 32GB DDR4, AMD 9070 XT). See docs/adr/0007-gateway-service-accounts.md.
# These targets need sudo and touch a live account (renaming the existing
# openclaw system user to wanda) -- run individually and verify each step
# before moving to the next, rather than `make gateways` blind on a live box.
# =============================================================================

# -- Create/rename the three no-sudo service accounts ---------------------------
gateway-accounts:
	@if id wanda &>/dev/null; then \
		echo "wanda already exists"; \
	elif id user &>/dev/null && [ "$$(getent passwd user | cut -d: -f6)" = "/home/openclaw" ]; then \
		echo "Renaming existing 'user' (openclaw) account to wanda -- this account has a live gateway service, stop it first if running:"; \
		echo "  systemctl --user -M user@ stop openclaw-gateway.service"; \
		sudo usermod -l wanda -d /home/wanda -m user; \
		sudo usermod -c wanda wanda; \
		echo "Renamed. Update any remaining references to the old 'user'/'openclaw' login (cron, other unit files) by hand."; \
	else \
		echo "No existing 'user' account found at /home/openclaw -- creating wanda fresh"; \
		sudo useradd -r -m -s /bin/bash -c wanda wanda; \
	fi
	@if id cosmo &>/dev/null; then echo "cosmo already exists"; \
	else sudo useradd -r -m -s /bin/bash -c cosmo cosmo; fi
	@if id lms &>/dev/null; then echo "lms already exists"; \
	else sudo useradd -r -m -s /bin/bash -c lms lms; fi
	sudo usermod -aG video,render lms
	sudo loginctl enable-linger wanda cosmo lms
	@echo "Accounts ready: wanda, cosmo (no extra groups), lms (video, render)"

# -- POSIX ACLs enforcing the one-way visibility boundary -----------------------
gateway-acls:
	sudo setfacl -m u:wanda:--x /home/jon
	sudo setfacl -R -m u:wanda:rwx -m d:u:wanda:rwx "$(USERSPACE_ROOT)"
	sudo setfacl -R -m u:wanda:r-x -m d:u:wanda:r-x "$(HERMES_ROOT)"
	sudo setfacl -m u:cosmo:--x /home/jon
	sudo setfacl -R -m u:cosmo:rwx -m d:u:cosmo:rwx "$(HERMES_ROOT)"
	@echo "ACLs applied: wanda rwx userspace / r-x hermes subtree; cosmo rwx hermes subtree only"
	@echo "Verify with: getfacl $(USERSPACE_ROOT) && getfacl $(HERMES_ROOT)"

# -- wanda's openclaw-scoped gateway ---------------------------------------------
openclaw-gateway:
	@command -v jq >/dev/null || { echo "jq not found -- install it first (it's in src/HellFireAE/Makefile's apt target, or: sudo pacman -S jq / sudo apt-get install jq)"; exit 1; }
	sudo -u wanda mkdir -p /home/wanda/.config/systemd/user
	sudo cp "$(CURDIR)/config/systemd/openclaw-gateway.service" /home/wanda/.config/systemd/user/openclaw-gateway.service
	sudo chown wanda:wanda /home/wanda/.config/systemd/user/openclaw-gateway.service
	sudo -u wanda XDG_RUNTIME_DIR=/run/user/$$(id -u wanda) systemctl --user daemon-reload
	sudo -u wanda XDG_RUNTIME_DIR=/run/user/$$(id -u wanda) systemctl --user enable --now openclaw-gateway.service
	@if sudo -u wanda test -f /home/wanda/.openclaw/openclaw.json; then \
		sudo -u wanda sh -c "jq --arg ws '$(USERSPACE_ROOT)' '.agents.defaults.workspace = \$$ws' /home/wanda/.openclaw/openclaw.json > /home/wanda/.openclaw/.openclaw.json.tmp && mv /home/wanda/.openclaw/.openclaw.json.tmp /home/wanda/.openclaw/openclaw.json"; \
		echo "openclaw.json agents.defaults.workspace -> $(USERSPACE_ROOT)"; \
	else \
		sudo -u wanda sh -c "jq --arg ws '$(USERSPACE_ROOT)' '.agents.defaults.workspace = \$$ws' '$(CURDIR)/config/openclaw/openclaw.json.example' > /home/wanda/.openclaw/openclaw.json"; \
		echo "Seeded /home/wanda/.openclaw/openclaw.json from config/openclaw/openclaw.json.example (workspace -> $(USERSPACE_ROOT))."; \
		echo "Fill in the SET_ME apiKey fields (its own credentials, restore the rest from the 1Password backup if this is the reinstalled desktop box, or set new ones)."; \
	fi

# -- cosmo's hermes-scoped gateway ------------------------------------------------
hermes-gateway:
	@command -v jq >/dev/null || { echo "jq not found -- install it first (it's in src/HellFireAE/Makefile's apt target, or: sudo pacman -S jq / sudo apt-get install jq)"; exit 1; }
	sudo -u cosmo mkdir -p /home/cosmo/.config/systemd/user /home/cosmo/.openclaw
	sudo cp "$(CURDIR)/config/systemd/hermes-gateway.service" /home/cosmo/.config/systemd/user/hermes-gateway.service
	sudo chown cosmo:cosmo /home/cosmo/.config/systemd/user/hermes-gateway.service
	sudo -u cosmo XDG_RUNTIME_DIR=/run/user/$$(id -u cosmo) systemctl --user daemon-reload
	sudo -u cosmo XDG_RUNTIME_DIR=/run/user/$$(id -u cosmo) systemctl --user enable --now hermes-gateway.service
	@if sudo -u cosmo test -f /home/cosmo/.openclaw/openclaw.json; then \
		sudo -u cosmo sh -c "jq --arg ws '$(HERMES_ROOT)' '.agents.defaults.workspace = \$$ws | .gateway.port = 9119' /home/cosmo/.openclaw/openclaw.json > /home/cosmo/.openclaw/.openclaw.json.tmp && mv /home/cosmo/.openclaw/.openclaw.json.tmp /home/cosmo/.openclaw/openclaw.json"; \
		echo "openclaw.json agents.defaults.workspace -> $(HERMES_ROOT), gateway.port -> 9119"; \
	else \
		sudo -u cosmo sh -c "jq --arg ws '$(HERMES_ROOT)' '.agents.defaults.workspace = \$$ws | .gateway.port = 9119' '$(CURDIR)/config/openclaw/openclaw.json.example' > /home/cosmo/.openclaw/openclaw.json"; \
		echo "Seeded /home/cosmo/.openclaw/openclaw.json from config/openclaw/openclaw.json.example (workspace -> $(HERMES_ROOT), port -> 9119)."; \
		echo "Fill in the SET_ME apiKey fields with cosmo's OWN credentials -- do not reuse wanda's or jon's."; \
	fi

# -- cosmo's own claude/codex/gemini/qwen config, isolated from jon and wanda ----
# wanda gets the same treatment eventually (per docs/adr/0007) but is not MVP yet.
cosmo-cli-config:
	sudo -u cosmo mkdir -p /home/cosmo/.claude /home/cosmo/.codex /home/cosmo/.gemini /home/cosmo/.qwen
	sudo cp "$(CURDIR)/config/claude/settings.local.json" "$(CURDIR)/config/claude/.mcp.json" /home/cosmo/.claude/
	sudo chown -R cosmo:cosmo /home/cosmo/.claude /home/cosmo/.codex /home/cosmo/.gemini /home/cosmo/.qwen
	@echo "Seeded /home/cosmo/.claude with non-secret defaults (empty MCP servers, sandbox off)."
	@echo "codex/gemini/qwen dirs created empty -- each CLI populates its own defaults on first run."
	@echo "Each tool still needs its OWN login/API key for cosmo, separate from jon's and wanda's:"
	@echo "  sudo -u cosmo -i"
	@echo "  claude login   # (and the codex/gemini/qwen equivalents)"

# -- lms: shared GPU inference server (only account touching the GPU) -----------
lms-cli:
	@if sudo -u lms test -x /home/lms/.lmstudio/bin/lms; then \
		echo "lms CLI already installed"; \
	else \
		echo "lms CLI not found under /home/lms/.lmstudio/bin/lms."; \
		echo "No verified unattended install command for the headless CLI -- follow https://lmstudio.ai/docs/cli"; \
		echo "as the lms account (sudo -u lms -i), then re-run 'make lms-cli' to confirm."; \
	fi

lms-server: lms-cli
	sudo -u lms mkdir -p /home/lms/.config/systemd/user
	sudo cp "$(CURDIR)/config/systemd/lms-server.service" /home/lms/.config/systemd/user/lms-server.service
	sudo chown lms:lms /home/lms/.config/systemd/user/lms-server.service
	sudo -u lms XDG_RUNTIME_DIR=/run/user/$$(id -u lms) systemctl --user daemon-reload
	sudo -u lms XDG_RUNTIME_DIR=/run/user/$$(id -u lms) systemctl --user enable --now lms-server.service
	@echo "lms-server installed. wanda/cosmo call it over loopback at 127.0.0.1:1234 -- no GPU device access needed on their end."

gateways: gateway-accounts gateway-acls openclaw-gateway hermes-gateway cosmo-cli-config lms-server

# =============================================================================
# Inference stack on wanda: llama.cpp + llama-swap (account lms) behind LiteLLM
# (account router, no GPU). Deliberately NOT part of `gateways`: LM Studio
# (lms-server, :1234) is live; llama-enable refuses to run until it is stopped.
# See docs/adr/0009-llamacpp-llamaswap-litellm-router.md.
# =============================================================================

llama-install:
	@id lms &>/dev/null || { echo "account lms does not exist -- run 'make gateway-accounts' first"; exit 1; }
	@test -d "$(LLAMA_SPIKE)/vulkan/$(LLAMA_BUILD)" || { echo "missing $(LLAMA_SPIKE)/vulkan/$(LLAMA_BUILD) (set LLAMA_SPIKE)"; exit 1; }
	@test -x "$(LLAMA_SPIKE)/swap/llama-swap" || { echo "missing $(LLAMA_SPIKE)/swap/llama-swap (set LLAMA_SPIKE)"; exit 1; }
	sudo -u lms mkdir -p /home/lms/llama/$(LLAMA_BUILD)
	sudo cp -a "$(LLAMA_SPIKE)/vulkan/$(LLAMA_BUILD)/." /home/lms/llama/$(LLAMA_BUILD)/
	sudo cp -a "$(LLAMA_SPIKE)/swap/llama-swap" /home/lms/llama/llama-swap
	sudo chown -R lms:lms /home/lms/llama
	sudo -u lms /home/lms/llama/llama-swap --version
	@echo "llama.cpp + llama-swap installed under /home/lms/llama (llama-swap runs as lms)"

llama-models:
	@id lms &>/dev/null || { echo "account lms does not exist -- run 'make gateway-accounts' first"; exit 1; }
	@need=0; \
	for m in $(LLAMA_MODELS); do \
		test -d "$(MODELS_SRC)/$$m" || { echo "missing model dir $(MODELS_SRC)/$$m (set MODELS_SRC)"; exit 1; }; \
		b=$$(find "$(MODELS_SRC)/$$m" -type f ! -name '*.off' ! -name 'mmproj*' -printf '%s\n' | awk '{s+=$$1} END{print s+0}'); \
		echo "  $$m: $$(numfmt --to=iec $$b)"; \
		need=$$((need + b)); \
	done; \
	avail=$$(df --output=avail -B1 /home | tail -n1 | tr -d ' '); \
	echo "total to copy: $$(numfmt --to=iec $$need), free on /home: $$(numfmt --to=iec $$avail)"; \
	[ "$$avail" -gt "$$need" ] || { echo "not enough free disk on /home"; exit 1; }
	sudo -u lms mkdir -p /home/lms/models
	@for m in $(LLAMA_MODELS); do \
		echo "copying $$m"; \
		tar -C "$(MODELS_SRC)" --exclude='*.off' --exclude='mmproj*' -cf - "$$m" | sudo tar -C /home/lms/models -xf - || exit 1; \
	done
	sudo chown -R lms:lms /home/lms/models
	@echo "models copied to /home/lms/models (*.off excluded)"

llama-swap-config:
	sudo -u lms mkdir -p /home/lms/.config/llama-swap
	sudo cp "$(CURDIR)/config/llama-swap/config.yaml" /home/lms/.config/llama-swap/config.yaml
	sudo chown lms:lms /home/lms/.config/llama-swap/config.yaml
	sudo -u lms /home/lms/llama/llama-swap -config /home/lms/.config/llama-swap/config.yaml -validate
	@echo "llama-swap config installed and validated"

llama-swap:
	sudo -u lms mkdir -p /home/lms/.config/systemd/user
	sudo cp "$(CURDIR)/config/systemd/llama-swap.service" /home/lms/.config/systemd/user/llama-swap.service
	sudo chown lms:lms /home/lms/.config/systemd/user/llama-swap.service
	sudo -u lms XDG_RUNTIME_DIR=/run/user/$$(id -u lms) systemctl --user daemon-reload
	@echo "llama-swap.service installed but DISABLED and not started (port 8089). Cut over with: make llama-enable"

# -- router: LiteLLM account (no sudo, no GPU groups) ---------------------------
router-account:
	@if id router &>/dev/null; then echo "router already exists"; \
	else sudo useradd -r -m -s /bin/bash -c router router; fi
	sudo loginctl enable-linger router
	@echo "Account ready: router (no sudo, no video/render groups)"

litellm-install:
	@[ -n "$(LITELLM_VERSION)" ] || { echo "LITELLM_VERSION is not set -- take the pinned version from conductor/tracks/llamacpp_llamaswap_20261207/spike-results.md and run: make litellm-install LITELLM_VERSION=x.y.z"; exit 1; }
	@id router &>/dev/null || { echo "account router does not exist -- run 'make router-account' first"; exit 1; }
	sudo -u router mkdir -p /home/router/.venvs /home/router/.config/litellm /home/router/.config/systemd/user
	sudo -u router python3 -m venv /home/router/.venvs/litellm
	sudo -u router /home/router/.venvs/litellm/bin/pip install --upgrade pip
	sudo -u router /home/router/.venvs/litellm/bin/pip install 'litellm[proxy]==$(LITELLM_VERSION)'
	sudo cp "$(CURDIR)/config/litellm/config.yaml" /home/router/.config/litellm/config.yaml
	sudo chown router:router /home/router/.config/litellm/config.yaml
	@if sudo test -f $(LITELLM_ENV); then \
		echo "$(LITELLM_ENV) exists -- left untouched"; \
	else \
		sudo install -m 0600 -o router -g router "$(CURDIR)/config/litellm/env.example" $(LITELLM_ENV); \
		echo "Seeded $(LITELLM_ENV) (0600). Set LITELLM_MASTER_KEY to a real secret (replace SET_ME) before llama-enable."; \
	fi
	sudo cp "$(CURDIR)/config/systemd/litellm.service" /home/router/.config/systemd/user/litellm.service
	sudo chown router:router /home/router/.config/systemd/user/litellm.service
	sudo -u router XDG_RUNTIME_DIR=/run/user/$$(id -u router) systemctl --user daemon-reload
	@echo "litellm installed but DISABLED and not started (port 4000). Cut over with: make llama-enable"

# -- gated cutover: never touches lms-server (disabling it is plan Phase 4) ---------
llama-enable:
	@if ss -ltn | awk 'NR>1 {print $$4}' | grep -Eq '[:.]1234$$'; then \
		echo "refusing: something is listening on :1234 (LM Studio?) -- stop it first"; exit 1; fi
	@if pgrep -x lm-studio >/dev/null; then \
		echo "refusing: the LM Studio app is running -- quit it first"; exit 1; fi
	@if sudo -u lms XDG_RUNTIME_DIR=/run/user/$$(id -u lms) systemctl --user is-active --quiet lms-server.service; then \
		echo "refusing: lms-server.service is active -- stop it first (this target never disables it)"; exit 1; fi
	@if ! sudo test -f $(LITELLM_ENV) || sudo grep -q SET_ME $(LITELLM_ENV); then \
		echo "refusing: $(LITELLM_ENV) missing or still contains SET_ME -- set LITELLM_MASTER_KEY first"; exit 1; fi
	sudo -u lms XDG_RUNTIME_DIR=/run/user/$$(id -u lms) systemctl --user enable --now llama-swap.service
	sudo -u router XDG_RUNTIME_DIR=/run/user/$$(id -u router) systemctl --user enable --now litellm.service
	@echo "llama-swap (:8089) and litellm (:4000) enabled. Verify with: make llama-check"

llama-check:
	@key=$$(sudo sed -n 's/^LITELLM_MASTER_KEY=//p' $(LITELLM_ENV) | head -n1 | tr -d "\"'"); \
	[ -n "$$key" ] || { echo "no LITELLM_MASTER_KEY in $(LITELLM_ENV)"; exit 1; }; \
	export INFERENCE_API_KEY="$$key"; \
	rc=0; \
	bash "$(CURDIR)/scripts/check-inference.sh" --url http://127.0.0.1:4000 --model qwen4-35b-a3b --model gemma4-12b --timeout 120 || rc=1; \
	bash "$(CURDIR)/scripts/check-inference.sh" --url http://127.0.0.1:4000 --embedding --model $(EMBED_MODEL) --timeout 120 || rc=1; \
	exit $$rc

# =============================================================================
# desktop: separate machine (i7-8700K, RTX 3080, native CUDA) -- NOT wanda-box.
# Runs TTS/STT as jon directly (no account sandboxing here; desktop isn't part
# of the wanda/cosmo/lms security boundary, just a GPU helper reachable over
# tailnet). See docs/adr/0007-gateway-service-accounts.md.
# =============================================================================

# -- faster-qwen3-tts, native CUDA (upstream-supported, no ROCm substitution needed) --
desktop-tts:
	git -C "$(HOME)" clone --depth 1 https://github.com/andimarafioti/faster-qwen3-tts.git 2>/dev/null || \
		git -C "$(HOME)/faster-qwen3-tts" pull --ff-only
	python3 -m venv "$(HOME)/.venvs/faster-qwen3-tts"
	"$(HOME)/.venvs/faster-qwen3-tts/bin/pip" install --upgrade pip
	"$(HOME)/.venvs/faster-qwen3-tts/bin/pip" install "faster-qwen3-tts[demo]"
	@echo "Provide a reference clip at $(HOME)/faster-qwen3-tts/ref_audio.wav and edit --ref-text in the unit file before enabling."
	mkdir -p "$(HOME)/.config/systemd/user"
	cp "$(CURDIR)/config/systemd/desktop-tts.service" "$(HOME)/.config/systemd/user/desktop-tts.service"
	systemctl --user daemon-reload
	@echo "Unit installed but not enabled -- run manually once first to confirm it starts cleanly:"
	@echo "  $(HOME)/.venvs/faster-qwen3-tts/bin/python $(HOME)/faster-qwen3-tts/examples/openai_server.py --ref-audio ... --ref-text ... --language English --port 8000"
	@echo "Then: systemctl --user enable --now desktop-tts.service"

# -- faster-whisper (turbo model) via speaches, native CUDA -----------------------
desktop-stt:
	@echo "Non-Docker launch command for speaches is unverified -- see TODO in config/systemd/desktop-stt.service."
	@echo "Confirm manually first (set up speaches/faster-whisper, a turbo model, device=cuda),"
	@echo "update desktop-stt.service's ExecStart to match, then re-run 'make desktop-stt'."
	mkdir -p "$(HOME)/.config/systemd/user"
	cp "$(CURDIR)/config/systemd/desktop-stt.service" "$(HOME)/.config/systemd/user/desktop-stt.service"
	systemctl --user daemon-reload
	@echo "Unit installed but not enabled until ExecStart is verified. Then: systemctl --user enable --now desktop-stt.service"
	@echo "wanda-box's openclaw.json media.models: replace the 'parakeet' entry with this endpoint over tailnet (desktop.mist-cat.ts.net:8001)."

# --- issue <-> track state (ADR 0010) ---
track-sync-check:
	python3 scripts/track-sync.py

track-sync:
	python3 scripts/track-sync.py --apply

# --- charter config seeds (ADR 0011) ---
check-seeds:
	bash scripts/check-seeds.sh
	bash scripts/check-standing-rules.sh

seed-charter: check-seeds
	bash scripts/seed-charter.sh

seed-charter-apply: check-seeds
	bash scripts/seed-charter.sh --apply

# -- project-level wiring (ADR 0011 addendum 2026-12-08) --------------------------

seed-charter-project: check-seeds
	bash scripts/seed-charter.sh --project

seed-charter-project-apply: check-seeds hooks-verify
	bash scripts/seed-charter.sh --project --apply

# Read-only: engine hooks reached through conductor/hooks (ADR 0012). No test suite runs here.
hooks-verify:
	@link="$(CURDIR)/conductor/hooks"; eng="$(CURDIR)/conductor-engine/hooks"; rc=0; \
	[ -d "$$link" ] && [ -d "$$eng" ] || { echo "hooks-verify: conductor/hooks or conductor-engine/hooks missing; run ./scripts/link-conductor.sh and the engine submodule init"; exit 1; }; \
	[ "$$(cd "$$link" && pwd -P)" = "$$(cd "$$eng" && pwd -P)" ] || { echo "hooks-verify: conductor/hooks does not resolve into conductor-engine/hooks; run ./scripts/link-conductor.sh"; exit 1; }; \
	for f in compas.sh agent-gate-compas.sh; do \
		test -f "$$link/$$f" || { echo "hooks-verify: missing $$link/$$f"; rc=1; continue; }; \
		bash -n "$$link/$$f" || { echo "hooks-verify: bash -n failed on $$f"; rc=1; }; \
	done; \
	test -f "$$link/compas-validate.jq" || { echo "hooks-verify: missing $$link/compas-validate.jq"; rc=1; }; \
	for t in compas.test.sh agent-gate.test.sh; do \
		test -f "$$link/$$t" || { echo "hooks-verify: missing suite $$t"; rc=1; }; \
	done; \
	pin="$$(git -C "$(CURDIR)" rev-parse :conductor-engine 2>/dev/null)"; head="$$(git -C "$(CURDIR)/conductor-engine" rev-parse HEAD 2>/dev/null)"; \
	if [ -n "$$pin" ] && [ "$$head" = "$$pin" ]; then echo "hooks-verify: engine HEAD is the recorded pin $$pin"; \
	else echo "hooks-verify: engine HEAD '$$head' is not the recorded pin '$$pin'; check out the pinned commit (git submodule update conductor-engine)"; rc=1; fi; \
	[ $$rc -eq 0 ] && echo "hooks-verify: conductor/hooks resolves to conductor-engine/hooks, hook files present, bash -n ok, suite files present (suites not run)"; \
	exit $$rc

# Read-only: submodules present, pinned and clean, then the engine hook link check (ADR 0012). Never writes.
verify:
	@rc=0; bash scripts/verify-workspace.sh || rc=1; $(MAKE) --no-print-directory hooks-verify || rc=1; exit $$rc

# Initialises missing submodules and links the engine, then runs the hook link check. Refuses on any drifted or dirty checkout.
bootstrap:
	@bash scripts/bootstrap-workspace.sh
	@$(MAKE) --no-print-directory hooks-verify

# Read-only: lists tracked files that carry the origin owner, home path, or HEAD author identity. Not part of verify or bootstrap.
scan-identity:
	@bash scripts/scan-identity.sh

# Read-only: lists tracked files that contain credential-shaped text (eight fixed patterns). Not part of verify or bootstrap.
scan-secrets:
	@bash scripts/scan-secrets.sh

# Read-only: prints the steps that add a repo as a submodule; changes nothing
add-repo-steps:
	@bash scripts/add-repo-steps.sh "$(REPO_NAME)" "$(REPO_URL)"

# -- Claude Remote Control user unit (config/systemd/claude-remote-control.service) --
# No sudo. Installs a copy of the unit into the user's systemd dir. Linger (boot without login) is NOT set here: see the setup doc.
claude-remote-control-install:
	@test -x "$(HOME)/.local/bin/claude" || { echo "missing $(HOME)/.local/bin/claude; install Claude Code first" >&2; exit 1; }
	mkdir -p "$(HOME)/.config/systemd/user"
	@dst="$(HOME)/.config/systemd/user/claude-remote-control.service"; \
	if [ -f "$$dst" ] && ! cmp -s "$(CURDIR)/config/systemd/claude-remote-control.service" "$$dst"; then \
	  dir="$(HOME)/.local/state/claude-remote-control"; \
	  mkdir -p "$$dir" || { echo "backup failed: cannot create $$dir; unit not installed" >&2; exit 1; }; \
	  bak="$$(mktemp "$$dir/claude-remote-control.service.$$(date +%Y%m%d-%H%M%S).XXXXXX.bak")" || { echo "backup failed: cannot create a backup file in $$dir; unit not installed" >&2; exit 1; }; \
	  cp "$$dst" "$$bak" || { echo "backup failed: cannot copy $$dst to $$bak; unit not installed" >&2; exit 1; }; \
	  echo "backed up differing unit to $$bak"; \
	fi; \
	install -m 0644 "$(CURDIR)/config/systemd/claude-remote-control.service" "$$dst"
	systemctl --user daemon-reload
	systemctl --user enable --now claude-remote-control.service
	@echo "Enabled and started if it was not running. Not restarted here; check: systemctl --user status claude-remote-control.service"
	@echo "Boot without login needs linger, which is not set by this target. See config/systemd/claude-remote-control.md"

# Disables and stops the user unit. Keeps the unit file, so re-enable is: make claude-remote-control-install
claude-remote-control-disable:
	systemctl --user disable --now claude-remote-control.service
	@echo "Disabled and stopped. Unit file kept at $(HOME)/.config/systemd/user/claude-remote-control.service"
