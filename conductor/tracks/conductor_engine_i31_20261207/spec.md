# Spec: Forkable workspace bootstrap (conductor-engine#31)

Source of truth: GitHub issue HellFireAE/conductor-engine#31 (private repo). This file points to it so the public orchestrator repo does not copy private text.

## Goal
Anyone can fork a workspace repo and get a deterministic `src/*` of pinned submodules, with the charter, hooks and engine pin carried over, via `make bootstrap`.

## Scope
1. A manifest naming every repo the workspace needs, backed by pinned submodules.
2. `make bootstrap`, `make verify` and `make add-repo` targets.
3. No personal identity or secrets in tracked files.
4. A fork-and-go doc.

## Out of scope
Changing any existing repo's mounts without the owner's approval.

## Blocked by
Per-track router state from conductor-engine#27.

## Done when
Plan phases are checked and the Teacher grades each PASS.
