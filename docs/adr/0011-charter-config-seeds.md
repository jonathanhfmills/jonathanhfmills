# Charter agent config is seeded from tracked fragments, never symlinked or committed live

## Status
Accepted

## Context
The charter (Student and Teacher seats, hooks, agent definitions) must survive a machine rebuild, so its config has to live in this repo. The live files `~/.claude/settings.json`, `~/.codex/config.toml` and `~/.gemini/antigravity-cli/settings.json` are shared with other tools and hold secrets and personal paths, so they cannot be committed or replaced wholesale.

## Decision
- Tracked `*.charter.*` fragments live under `config/claude`, `config/codex` and `config/agy`. `scripts/seed-charter.sh` merges them into the live files with `jq` (JSON) or marker blocks (TOML). Dry-run is the default, `--apply` makes backups first, and live files are never symlinked.
- `scripts/check-seeds.sh` scans the fragments and `config/claude/agents` for tokens, `env` blocks, auth files, bearer headers, home paths and endpoint or workspace-trust settings. It gates both seed targets in the Makefile.
- Seats: Student is `logic`, Teacher is `action`. The `general-purpose` and `claude` agents are denied.
- Hooks run from a dedicated clone at `$HOME/.claude/hooks/hfae`, wired only when `$HOME/.claude/hooks/hfae/config/.claude/hooks/compas.sh` exists in that clone. The file appears only once a revision containing HellFireAE PR #11 is checked out; the script skips hooks with a warning otherwise.
- Agent definitions are canonical in `config/claude/agents`.
- The codex Teacher is read-only, enforced per invocation with `codex exec -s read-only` rather than by config alone.

## Consequences
- A rebuilt machine regains the charter with `make seed-charter-apply`.
- Other tools' settings in the live files are preserved, since only charter keys are merged.
- Fragments must stay free of secrets; the check is a pattern scan and not a proof, so review diffs too.
- Hook wiring is gated on that file's presence, so it follows whichever revision the dedicated clone has checked out.
- Read-only for codex depends on callers passing the flag.
