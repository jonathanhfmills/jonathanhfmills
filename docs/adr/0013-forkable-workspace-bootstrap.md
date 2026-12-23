# A fork of the workspace starts from `.gitmodules` and pinned gitlinks

## Status
Accepted: slices 1 to 3c are implemented and pushed; this record documents the design of HellFireAE/conductor-engine#31 as built through slice 3c.

## Context
The workspace mounts every project as a git submodule under `src/<name>`, plus the pinned `conductor-engine/` at the root. A person who forks the workspace needs a deterministic `src/*` and the charter carried over, without personal identity or secrets in tracked files. Before this decision the repo had no single read-only check that the mounted repos matched their pins, no one-command bootstrap for a fresh clone, no scan for the owner's identity in tracked files, and no fork guide.

## Decision
- The manifest is `.gitmodules` plus the gitlinks recorded in the index. There is no second manifest file. A repo is "in the workspace" when it is listed in `.gitmodules` and has a gitlink recorded in the index. The scripts check that pairing and the pinned commit; they do not restrict the path. The add-repo helper only prints steps for entries under `src/`.
- `make verify` (`scripts/verify-workspace.sh`) is read-only. It reports each submodule as ok, missing, unpinned, drifted, dirty or status-failed, and reports any gitlink recorded in the index whose path `.gitmodules` does not list (unlisted). `make verify` also runs `make hooks-verify` (ADR 0012) and fails when either part fails. The script exits 0 when clean, 1 on a finding or a fatal failure and 2 on a bad argument.
- `make bootstrap` (`scripts/bootstrap-workspace.sh`) brings a fresh clone to a verified state: it initialises only the submodules that verify reports as missing, links the engine with `scripts/link-conductor.sh`, then runs verify, and `make bootstrap` finishes with `make hooks-verify`. It refuses, changing nothing, unless every submodule is ok or missing, and it never moves a submodule that is already present.
- `make scan-identity` (`scripts/scan-identity.sh`) is a read-only scan of tracked files for the origin owner, a home path, and every distinct author name and author email in the history reachable from HEAD. It exits 1 when it finds any or fails. It searches tracked regular text files only (file names, binary files, untracked files and submodule contents are out of scope) and does not search for a value shorter than 4 characters. On the owner's own checkout it exits 1 by design, because the owner's organisation name appears in tracked files; a fork replaces those hits.
- `make add-repo-steps REPO_NAME=<name> REPO_URL=<url>` (`scripts/add-repo-steps.sh`) checks the name and address and prints the steps that add a repo: `git submodule add`, `make verify`, and a `chore:` commit of `.gitmodules` and the new path. It also refuses a `src/<name>` that already exists, is already listed in `.gitmodules` or is already in the index. It changes nothing.
- `FORKING.md` at the repo root is the fork guide. It follows the same order: a plain clone of the fork (a plain clone does not fetch the submodules), `make verify`, `make bootstrap`, `make scan-identity`, add a repo.
- Updating a pin is a deliberate commit of the new gitlink. `git submodule update --remote` is never part of the flow.

## Considered Options
- **A separate manifest file** (for example a list of repo names and commits) — rejected: it would duplicate `.gitmodules` and the index, and the copies could disagree.
- **A real `make add-repo` that runs `git submodule add`** — rejected for now: a real add changes `.gitmodules`, the index and `.git/config` together and needs its own end-to-end test. The target is named `add-repo-steps` so its name does not promise a change. A real add can be a later slice once it can be tested.
- **A bootstrap that updates every submodule to its remote head** — rejected: forks would not be deterministic and pins would move without review.
- **Rewriting identity in tracked files during bootstrap** — rejected: a scan that reports is safe to run anywhere; an automatic rewrite could damage history or legitimate text.

## Consequences
- A fork gets a reproducible `src/*` from a clone, an edit of the `url` lines in `.gitmodules` if the fork cannot reach the original addresses (see `FORKING.md` section 3), and `make bootstrap`, and can check itself with `make verify` at any time.
- The owner's own checkout exits 1 from `make scan-identity` because the owner's organisation name appears in tracked files, so the scan is a fork-time check, not a gate on the owner's repo.
- Adding a repo is still three manual steps. The helper only reduces mistakes in them.
- Known gaps recorded for later work: the two submodules that currently drift from their pins and are dirty need a pin decision, the submodule address schemes are not uniform, `FORKING.md` does not say what to replace scan hits with, and the add-repo-steps test script has no case that rejects `!` or `$` in an address.
- Each slice has its outcome recorded as a comment on HellFireAE/conductor-engine#31. The slice commits are `0cdb8d9` (verify), `0e9ee7e` (bootstrap), `1a00352` (scan-identity), `d6f6295` (fork guide) and `f10253a` (add-repo-steps).
