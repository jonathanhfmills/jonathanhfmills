# Forking this workspace

This repository is an orchestrator. It holds planning records and mounts project repositories as git submodules (under `src/`, plus `conductor-engine/`). The steps below take a fresh fork to a verified checkout. Terms such as Project and Work Item are defined in `GLOSSARY.md`.

Every example uses placeholders: `your-org` is your own account or organisation and `a client site` stands for any private project name. Do not paste real names into this file or into issues, commits or pull requests.

## 1. Fork and clone

Fork the repository to `your-org`, then clone your fork. A plain clone does not fetch the submodules.

```
git clone https://github.com/your-org/workspace.git
cd workspace
```

## 2. Check the state

```
make verify
```

`make verify` changes nothing. For every path in `.gitmodules` it prints one line, then one line for each gitlink that `.gitmodules` does not list (state `unlisted`), then a total such as `verify-workspace: 3 submodules, 0 ok, 3 findings`, then it checks that the linked conductor hooks are in place. The check script exits 1 if there is any finding, and the make target also fails if the hook check fails. The states are:

- `ok`: checked out at the commit this repository records, with no local changes.
- `missing`: not checked out yet. A fresh clone shows every submodule this way.
- `unpinned`: listed in `.gitmodules` but no commit is recorded for it.
- `drifted`: checked out at a different commit than the recorded one.
- `dirty`: has local changes or untracked files.
- `status-failed`: git could not report its status.
- `unlisted`: a commit is recorded for a path that `.gitmodules` does not list.

## 3. Bring a fresh clone up

```
make bootstrap
```

`make bootstrap` runs the same check first and refuses, changing nothing, unless every submodule is `ok` or `missing`, every missing path is free (not a symlink, not an occupied or non-empty directory, no symlinked parent) and `scripts/link-conductor.sh` exists. It then initialises each missing submodule at its recorded commit, links the shared conductor folders with `scripts/link-conductor.sh`, runs the verify check again and checks the hooks. It never moves a submodule that is already present: choosing which side of a drift to keep is your call. The make target exits non-zero if any of these steps fails.

The submodule addresses in `.gitmodules` point at the original owner's repositories, and some may need access you do not have. To use your own repositories, edit the `url` lines in `.gitmodules` and run `git submodule sync` before `make bootstrap`. The commits this repository records must exist in those repositories.

## 4. Find identity text before you publish

```
make scan-identity
```

`make scan-identity` changes nothing. It derives four values from your checkout and environment: the owner part of the `origin` remote URL, your home directory, and the author name and author email of the latest commit. It then lists every tracked regular file that contains one of them, as `path:line: pattern-name`. It prints the path but never the matching line. Values shorter than four characters are skipped and binary files are not searched. It prints a `scan-identity: patterns:` line first and a summary line such as `scan-identity: 12 files, 4 patterns, 0 findings` last. It exits 0 when nothing matches, 1 on a finding or on a failure (no git work tree, no value derivable, unreadable file), and 2 on a bad argument.

Run it in your fork after your first commit, so the latest commit carries your own identity, and replace what it lists. In a fresh clone the latest commit is still the original author's, so the author hits show where that identity sits. It is not part of `make verify` or `make bootstrap`.
