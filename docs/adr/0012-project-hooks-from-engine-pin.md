# Project hooks run from the conductor-engine pin, not the hooks clone

## Status
Accepted and applied: the wiring (template, seed script, verify target) is accepted, and the live flip of `.claude/settings.json` to `conductor/hooks` was applied (S6). A human fresh-session check remains a follow-up. Supersedes only the install-path part of [0011](0011-charter-config-seeds.md) for the project file.

## Context
ADR 0011 wires the charter project hooks from a dedicated clone at `$HOME/.claude/hooks/hfae`, pinned by commit. The hook code now lives in the shared, pinned `conductor-engine` submodule under `hooks/`, next to the workflow it serves. Keeping a second copy in a clone outside the repo means two places to pin and verify.

## Decision
- The project wiring runs hook scripts from `conductor/hooks`, a symlink made by `scripts/link-conductor.sh` to `../conductor-engine/hooks`. The engine pin in this repo is the single version of the hooks.
- `config/claude/settings.charter.project.json` is the project template. Its hook commands are engine-relative: `[ -n "$HFAE_ROUTER_OFF" ] || bash "$CLAUDE_PROJECT_DIR"/conductor/hooks/<file> <event>`. The tracked `Stop` command (`scripts/track-sync.py`) is not a charter hook and is not in the template.
- `scripts/seed-charter.sh --project` reads that template and probes `conductor/hooks/compas.sh` before wiring. `--unwire` removes the matching commands (those containing `hooks/hfae` or `conductor/hooks`, so a stale clone command is still removed) and keeps other commands in the same group.
- `make hooks-verify` is the read-only check: the `conductor-engine` checkout HEAD equals the commit recorded in the orchestrator index, `conductor/hooks` resolves into `conductor-engine/hooks`, the hook files pass `bash -n`, and the suite files are present. It runs no tests. `seed-charter-project-apply` depends on both `hfae-verify` and `hooks-verify`, so it stays guarded while the clone exists.
- The user-level (global) seed is unchanged and still uses the clone path from ADR 0011.

## Considered Options
- **Keep the clone as the project source** — rejected: a second copy to pin, and the engine pin would not govern the gate.
- **Copy the hook scripts into the orchestrator** — rejected: hooks belong with the engine (see the hooks README in the engine).
- **Wire the user-level config to the engine too** — rejected for now: global wiring is a separate design with its own ADR.

## Consequences
- Sessions now run hooks from `conductor/hooks` (the pinned engine). Rollback: `git checkout f86194c -- .claude/settings.json` restores the clone wiring (f86194c is the last commit before the flip; its file digest is 617079bae974857d4cd2722ed80bf1601f35ab8ef1e3cc479aadb004fd259971). The rollback needs the hooks clone at `$HOME/.claude/hooks/hfae` to still exist.
- The project file keeps only `$HOME`- or `$CLAUDE_PROJECT_DIR`-relative paths. No literal home path.
- Hook behaviour follows the engine pin, so an engine bump is a reviewed orchestrator commit, as for any submodule.
- A missing `conductor/hooks` fails open at the shell level (exit 127), the same accepted gap as ADR 0011 addendum H8. `make hooks-verify` before enablement is the mitigation.
