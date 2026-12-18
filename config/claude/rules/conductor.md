# Conductor workflow is binding in repos that have conductor/

When a repository has a `conductor/` directory, `conductor/workflow.md` is the working protocol, not background reading.

- Before editing code, read `conductor/workflow.md`, `conductor/product.md` and `conductor/tech-stack.md`. Follow the workflow's test, commit and verification steps. Skipping a step needs a recorded reason, not a quiet choice; in a charter-governed repo such as the orchestrator the reason comes from the charter.
- Plan work in the active track's `plan.md`, or in a Teacher-locked plan under a router label. Do the tasks in order. Mark `[ ]`, `[~]` and `[x]` as tasks start and finish.
- In a charter-governed repo such as the orchestrator, treat a "User Manual Verification" task as a charter call: get the feelings gut check and the Teacher grade, record the result, and continue. Ask the user only for items that are human-only (credentials, accounts, spending).
- Use the conductor skills for lifecycle steps: `conductor-new-track` for a new tracked feature, `conductor-implement` to run a plan, `conductor-status` to report, `conductor-review` to audit, `conductor-revert` to undo. In the orchestrator the charter's plan, lock, Student and grade steps stand in for these gates; do not run two planning gates for one change.
- Keep `spec.md`, `plan.md` and `tracks.md` current on disk so another agent can resume mid-track.
- In a charter-governed repo, main-thread edits go to a Student under a Teacher plan.
