# Specification: Gate runner, verify-pr and verdict state (conductor-engine issue #32 items 1-3)

## Context

Source issue: https://github.com/HellFireAE/conductor-engine/issues/32 (items 1-3 only). The issue is the source of truth for the wider problem. This spec links it and does not copy it.

## Decisions

- 2026-12-06: item 4 already done (workflow.md Track spec, 185350e); items 1-3 only
- 2026-12-06: gate runner and verify-pr are generic and carry no project values; a project passes its own allow/protect globs as flags (gate-run --allow/--protect, verify-pr --allow)
- 2026-12-06: verdict stored as a field in the per-task state entry, written by the teacher alone; no new file type
- 2026-12-06: the per-task state entry is the verdict file (fields verdict, verdict_at); the watcher half is a documented notification convention (notify on task status change only, no interim waiting notices), not engine code

## Overview

This track adds deterministic gate tooling to the engine. Item 1 is a gate runner, `scripts/gate-run.sh`, that runs the project's `## Quality gates` commands and reports pass or fail without model judgment. Item 2 is `scripts/verify-pr.sh`, a generic check of a PR's files, head SHA, title and base branch against flags. Item 3 records the outcome as a `verdict` field in the per-task state entry, which only the teacher writes. ADR 0022 amends ADR 0021 to record this. `workflow.md` and `agents/action.md` wire the new steps in. Item 4 is already done and is not touched here.

## Functional Requirements

### Gate runner (item 1)

- Usage: `scripts/gate-run.sh [--allow GLOB]... [--protect GLOB]... [--out FILE] -- GATE_CMD [GATE_CMD...]`. Gate commands are shell-string arguments after `--`. It holds no project paths or tool names.
- It runs all gates sequentially from the repo root (no stop-on-fail flag), logs to `tmp/gate-run/`, and prints one JSON object to stdout (and to `--out`).
- `--allow GLOB` reports changed paths matching none; `--protect GLOB` reports changed paths matching it.
- Gate strings are echoed in the JSON, so no inline secrets in gate commands.
- Exit 0 when all gates pass and scope is clean, 1 otherwise, 2 on usage error.
- `docs/gate-runner.md` documents the flags and exit codes.

### verify-pr (item 2)

- Usage: `scripts/verify-pr.sh --pr N [--repo OWNER/REPO] [--allow GLOB]... [--sha SHA] [--title-regex RE] [--base BRANCH]`.
- Checks, each run only when its flag is given: every PR file matches at least one `--allow` glob; head SHA starts with `--sha`; title matches `--title-regex`; base branch equals `--base`.
- It requires at least one check flag; with none it exits 2.
- It holds no project values. A project passes its own globs as flags.
- `docs/verify-pr.md` documents the flags and exit codes.

### Notification hygiene and verdict state (item 3)

- The teacher writes its verdict to a file, so a single hand-back cannot be lost to the one-report rule. The per-task state entry is that file.
- A watcher fires only on task status change, with no interim waiting notices. This is a documented convention, not engine code.

- ADR 0022 records the decision and amends ADR 0021.
- The per-task state entry gains `verdict` and `verdict_at` fields. `verdict` values are `PASS` and `FAIL`.
- Only the teacher writes the `verdict` field. No new file type is added.
- `workflow.md` and `agents/action.md` state the wiring: gates run, verify-pr runs, then the teacher writes the verdict.
- `docs/adr/index.md`, `docs/adr/AGENTS.md` and `ROADMAP.md` gain the new rows.

## Non-Functional Requirements

- Both scripts are POSIX-friendly bash with `set -euo pipefail`.
- No project values are hardcoded in either script.
- Existing ADR and workflow structure and tone are kept.

## Acceptance Criteria

- `scripts/gate-run.sh` and `scripts/verify-pr.sh` run with no project-specific values in the source.
- Each script exits non-zero on failure and zero on pass, as documented.
- `docs/gate-runner.md` and `docs/verify-pr.md` document flags and exit codes.
- ADR 0022 exists, is listed in `docs/adr/index.md`, and names ADR 0021 as amended.
- `docs/adr/AGENTS.md` and `ROADMAP.md` have the new rows.
- `workflow.md` and `agents/action.md` state that only the teacher writes `verdict`.
- The change touches only the paths in `metadata.json` `owns`.
- Teacher audit returns `VERDICT: PASS`.

## Out of Scope

- Any `settings.json` or hook change.
- GitHub Actions.
- Engine pointer bump in the company workspace.
- Closing conductor-engine issue #32.
- Item 4 (Track spec Context/Decisions section), already done in 185350e.
