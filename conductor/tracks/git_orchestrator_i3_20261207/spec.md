# feat: Stop hook that lists open issues as the block reason

Issue: [HellFireAE/git-orchestrator#3](https://github.com/HellFireAE/git-orchestrator/issues/3)

> Stub scaffolded by track-sync. Run /conductor:conductor-new-track to write the real spec.

## Issue body

## Goal

Add a Stop hook that keeps the orchestrator session from stopping while open GitHub issues remain in the repos it works on. The hook blocks the stop and returns an issue table as the reason. Claude reads the table as its to-do list and carries on.

## Scope

The hook only looks at repos this session works on:

- Repos mounted as submodules under `src/*` (read their paths and URLs from `.gitmodules`).
- Only where the remote owner is `HellFireAE` or `jonathanhfmills`. Any other owner is skipped.
- Nothing outside the orchestrator's own submodule list. No account-wide search.

Open question for the owner: `conductor-engine` is a submodule at the repo root, not under `src/*`, but the engine is also worked on in this session. Decide whether it is in scope, or add an explicit allow list entry.

## Behaviour

1. A command hook reads the hook JSON from stdin.
2. If `stop_hook_active` is true, allow the stop. This prevents an endless loop.
3. Resolve the in-scope repos from `.gitmodules` (owner filter above).
4. For each repo run `env -u GITHUB_TOKEN gh issue list --repo OWNER/REPO --state open --json number,title,labels,updatedAt`. This is read-only.
5. If no open issues are found, allow the stop.
6. Otherwise block. The reason is a markdown table with the columns repo, number, title and labels, followed by one line telling Claude to work the table under the student-teacher charter.
7. Add a retry cap (for example 3 blocks per session) so the hook cannot hold a session forever.

## Safety

- Read-only: the hook never writes to GitHub.
- Never print or log a token. Use `env -u GITHUB_TOKEN` on every `gh` call.
- If `gh` fails or is unauthenticated, allow the stop and put the error in the hook's stderr. A broken hook must not trap the session.
- Issues needing a human decision, such as merging or token rotation, stay listed. The reason text says to ask the user for those instead of acting.

## Acceptance

- Hook script and the `settings.json` registration are documented under `docs/`.
- With open issues in an in-scope repo, the stop is blocked once and the table appears.
- With only out-of-scope repos open, or none open, the stop is allowed.
- A second stop after a block is allowed when `stop_hook_active` is true.
- A failing `gh` call does not block the stop.
- Registering the hook in `settings.json` is human-only. The agent prepares the script and the snippet but does not edit settings.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
