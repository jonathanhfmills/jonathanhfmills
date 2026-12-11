# Reset guard passes quoted or obfuscated script names

Issue: [HellFireAE/HellFireAE#17](https://github.com/HellFireAE/HellFireAE/issues/17)

> Stub scaffolded by track-sync. Run /conductor:conductor-new-track to write the real spec.

## Issue body

## Problem

The human-only reset guard (`RESET_RE`, built on `CMDPOS` in `config/.claude/hooks/compas.sh`) only matches a bare script name. A quoted or obfuscated script name passes it for both the main thread and children:

- `'/x/compas.sh' reset ...` and `"/x/compas.sh" reset ...`
- `c\ompas.sh reset ...`
- `comp''as.sh reset ...`
- `$'/x/compas.sh' reset ...`

Found by a `codex exec` review of #16; the Teacher reproduced it (rc=0). It predates #15 and #16 and is not made worse by them. `PHASE_RE` and `LEARN_RE` share `CMDPOS`, so the same forms likely pass those guards too.

## Why it matters

The reset is meant to be human-only (ADR / router design). Anything that lets a child or the main thread run it defeats that control.

## Proposal

Decide between normalising the command (strip quotes and backslashes) before matching, or matching the quoted forms in the regex. Add tests for each form above, and keep the existing no-over-block cases. Needs its own plan lock and a codex grade.

Refs #41 (found while grading proposal 4).
