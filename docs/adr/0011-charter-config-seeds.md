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
- 2026-12-20: `make check-seeds` also runs `scripts/check-standing-rules.sh`, so a drift between the shared Standing rules bullets of config/claude/CLAUDE.md, config/codex/AGENTS.md and config/agy/GEMINI.md stops every `seed-charter*` target before any config is merged (HellFireAE/conductor-engine#168). It does not block a commit: the orchestrator has no CI and works on one main branch, and a pre-commit hook needs an install step and can be bypassed. A drift made between seed runs is found at the next run of the check.

## Addendum 2026-12-08: project-level hook wiring

This addendum adds to the record above. It does not replace the Decision or Consequences. Where it differs from the 2026 text above, the addendum applies to the project file only. The user-level behaviour is unchanged.

### Scope (D2)
- `scripts/seed-charter.sh --project` wires the charter hooks and the charter deny rules into the tracked `.claude/settings.json` of this repo, the orchestrator. The target is `$REPO/.claude/settings.json`. It is claude only: no codex, no agy, no `.claude/agents` symlink, and no merge into the user-level `~/.claude/settings.json`.
- `scripts/seed-charter.sh --project --unwire` removes every hook group whose command contains `hooks/hfae`. It keeps every other hook, including the tracked `Stop` track-sync hook.
- The user-level default is unchanged. Hook wiring at user level still runs through `make seed-charter-apply` only when the clone is present.
- Backups for `--project` go to `$HOME/.claude/seed-backups/<TS>/`, never into the repo. The tracked file must hold only `$HOME`-relative paths. The check `grep -c '/home/jon' .claude/settings.json` must print 0.

### Pin (D1)
- The hook clone lives at `$HOME/.claude/hooks/hfae`, detached at `d25d237ce8e2939059b96e2fbfddd1564ec4090e`. That is the squash commit of HellFireAE/HellFireAE PR #12, the gate that retired `Agent(Plan)` and set the phase rules. The four suites at that commit reported fail=0.
- Moving the pin is a deliberate commit in this repo, after the new revision is reviewed. Nothing updates the clone with `--remote`.
- 2026-12-08: pin moved to 86751b70989feb5fd2cffbaf4a8ee436a3c930ea (HellFireAE PR #13, which stops quoted text from triggering the main-thread test-runner deny); the bullet above records the pin at addendum time. Move pins by deliberate commit; `make hfae-verify` checks the clone against HFAE_PIN in the Makefile.

### Matchers (H7, D4)
- Project wiring uses the matchers `Agent|Task` and `Bash`. The `Write|Edit|MultiEdit|NotebookEdit` matcher is not wired. Without that choice the main thread could not write its own planning and tracking files under `docs/` and `conductor/`. Students write code inside the submodules, where their own charter gates them.
- Hook matchers match tool names only. They cannot see `subagent_type`. The allowlist (`Explore`, `feelings`, `logic`, `action`, with no `Plan`) is therefore enforced inside the gate scripts, not by the matcher. A narrower matcher would let an unlisted agent type skip the gate, so the matcher stays broad.

### Decisions and limits
- **H2, accepted: scope is the launch directory.** Claude Code reads project settings from the directory the session starts in. A session started inside `src/<repo>` does not load this file and is ungated by these hooks. Those sessions rely on their own repo's settings. This limit is accepted and documented here.
- **H3, kept: user-level denies.** `~/.claude/settings.json` keeps `Agent(general-purpose)` and `Agent(claude)`. Those rules are not changed by this addendum. Removing them would be a live-config write and needs its own decision.
- **H8, accepted: fail-open on a missing clone.** The wired command is `bash "$HOME/.claude/hooks/hfae/config/.claude/hooks/compas.sh" pretool` style, with no fallback. If the clone is missing, bash exits 127. Claude Code treats a non-2 exit as non-blocking, so the gate opens silently. This gap is accepted. The mitigation is a mandatory `make hfae-verify` before enablement and after any settings change. The verify target fails with a clear message when the clone is missing or the HEAD is not the pin.
- **Enablement is a separate step.** Writing the project file does not turn the gates on for the human. Applying `--project --apply` on the live file needs a human confirmation. Nothing in this addendum enables it.
- **Kill switch.** `HFAE_ROUTER_OFF=1` disables every wired hook. It must be set in the shell that launches Claude. A settings file value does not work.

### Rollback
1. Fastest: launch Claude with `HFAE_ROUTER_OFF=1` in the environment. No file changes.
2. Unwire: `bash scripts/seed-charter.sh --project --unwire --apply`. This removes every hfae hook group and keeps `Stop`.
3. Restore: copy the saved file back from `$HOME/.claude/seed-backups/<TS>/project-settings.json` with `cp -p`, then check it with `cmp` against the backup. `git checkout -- .claude/settings.json` also restores the committed version, which holds only the `Stop` hook.
- Unwire removes any owned deny rule from the project file, with no warning. The wire step warns when an owned deny is already in the target (`WARN: owned deny already in target: ... (--unwire would remove it)`). Check that warning before unwiring, and restore from `$HOME/.claude/seed-backups/<TS>/` if the rule was needed.

### Consequences
- The orchestrator's own sessions get the charter gates. Sessions started in `src/*` do not, as the H2 decision records.
- A missing clone fails open. The mandatory `make hfae-verify` is the only guard against that.
- Project wiring is reversible in one command and keeps dated backups outside the repo.
- Any change to the pin is a reviewed commit in this repo.
- 2026-12-09: pin moved from 86751b7 to c859333, the HellFireAE squash of PR #14 (compas router auto-registers unknown labels, Teacher allowed at explore, refusals name the unblocking step). Move pins by deliberate commit; `make hfae-verify` checks the clone against HFAE_PIN in the Makefile.
