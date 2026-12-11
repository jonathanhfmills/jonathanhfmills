# GitHub issues and conductor tracks stay in step

## Status
Accepted

## Context
Work was tracked in two places that drifted: GitHub issues and conductor tracks. Sessions ended with a goal marked done while issues stayed open, and closed issues left live tracks behind. The owner wants permanence across AI sessions: the issue state and the track state must always agree, and every stop must show what is still open.

## Decision
Every open GitHub issue in a repo mounted under `src/*` (recursively), in the HellFireAE org, or in the orchestrator's own repo has at least one conductor track. A track binds to exactly one issue through `"issue": "Owner/Repo#N"` in its `metadata.json`; one issue may have several tracks.

`scripts/track-sync.py` keeps them in step. GitHub is the source of truth and the script never writes to GitHub:
- Issue closed: its tracks move from `conductor/tracks/` to `conductor/archive/`.
- Issue reopened: its tracks move back.
- Open issue with no track: a stub track is scaffolded (metadata, spec, plan with one task to run conductor-new-track).
- It regenerates `conductor/tracks.md`, `conductor/STATUS.md` (next up, repos, issue table with type, priority, track and progress, PRs needing review) and one `conductor/reviews/<repo>-pr-<N>.md` per open PR, with its linked issues and tracks.

A Stop hook (`track-sync.py hook`, registered in `.claude/settings.json`) runs the sync and blocks the stop with the STATUS markdown while any issue or PR is open. `stop_hook_active` allows the stop, and a cap of 3 blocks per session stops the hook holding a session forever. A failing `gh` call allows the stop.

The owner triages first. An open issue is triaged once it carries a `priority:` label or has a real (non-stub) track. Stubs are scaffolded only for triaged issues, and the hook blocks only while a triaged issue or an open PR remains. Untriaged issues are listed under "Awaiting your triage" and never block a stop.

Priority and type come from labels (`priority: x`, `bug`, `enhancement`, `documentation`) because the token has no `read:project` scope. Reading Projects v2 fields needs `gh auth refresh -s read:project`.

## Considered Options
- **Track state only in conductor** — rejected: issues are what other people and repos see, so they stay authoritative.
- **Non-blocking stop hook that only prints** — rejected: the table must reach the model as its to-do list, and a printed message does not.
- **Writing to GitHub (close issues, post comments) from the hook** — rejected: the hook stays read-only; closing and merging are charter calls made by the agents, see the 2026-12-11 note.

## Consequences
- Closed work is archived automatically; archived tracks stay in git history and in `conductor/archive/`.
- Stub tracks appear for every open issue and keep the hook blocking until someone writes a real spec and plan, so forward movement is built in.
- The hook rewrites tracked files on every stop. Nothing is committed automatically.
- Issues in repos outside the HellFireAE and jonathanhfmills owners are never listed.
- Repos with issues disabled (lucid-memory) are skipped silently.

## Notes

2026-12-10: the Stop hook block now opens with a short workflow reminder and lists, under each next-up issue, its track spec and plan paths and the next unticked plan line.

2026-12-11: closing issues and merging pull requests are charter calls, not human gates. The owner confirmed none of these systems reach production or customers, so a wrong call is fixed by a later amendment or by reopening the issue. Before the Teacher-and-feelings chain closes an issue it must have the Teacher check the issue's acceptance against the merged work and the feelings seat gut-check it with the logic facts in the question; the closing comment says what was verified and what was not. The hook still never writes to GitHub.
