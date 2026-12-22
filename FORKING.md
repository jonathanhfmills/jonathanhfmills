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

`make scan-identity` changes nothing. It derives its identity strings from your checkout and environment: the owner part of the `origin` remote URL, your home directory, and every distinct author name and author email in the history reachable from `HEAD`. It then lists every tracked regular file that contains one of them, as `path:line: pattern-name`. It prints the path but never the matching line. Strings shorter than 4 characters are skipped and binary files are not searched. It prints a `scan-identity: patterns:` line first and a summary line such as `scan-identity: 12 files, 4 patterns, 0 findings` last. It exits 0 when nothing matches, 1 on a finding or on a failure (no git work tree, no derivable string, no readable history at `HEAD`, unreadable file), and 2 on a bad argument.

Run it in your fork after your first commit, and replace what it lists. A fork's history keeps the original author's commits, so their name and email are listed too: a fork's first scan shows more hits, and that over-reporting is deliberate. In a fresh clone the author hits show where that identity sits. A shallow clone sees only its visible history, so the scan prints a note line and can miss an author outside that window; run `git fetch --unshallow` before you rely on it. A repository with no commit at `HEAD` cannot be scanned, and the scan exits 1. It is not part of `make verify` or `make bootstrap`.

`make scan-identity` finds only text derived from those values in the current tracked files, so a clean result does not mean nothing personal remains. For example, the wakatime badge near the top of `README.md` embeds a personal wakatime user id in its URL, which the scan cannot find. Replace or remove that badge by hand, and do the same for any other badge or link that embeds a personal id. Older commits keep their original author.

In the original repository, `make scan-identity` lists three kinds of file. A fork's scan also reports the original authors whose commits stay in history, but it otherwise searches for your own values, so it lists original-owner text only where that text matches one of them, and you have to find the rest yourself. Configuration for services and commands on the original host holds home paths: the unit files under `config/systemd/`, `config/llama-swap/config.yaml` and `Makefile`. Edit them for your host before you use them. The work records under `conductor/tracks/`, `conductor/archive/` and `docs/adr/` hold the original owner's home paths or the owner of the origin URL; delete or rewrite the ones you do not want to publish. `conductor/STATUS.md` and `conductor/tracks.md` are written by `scripts/track-sync.py --apply`. They hold the owner of the origin URL, and the script lists the repositories of the organisation named in its `ORG` constant, so a rerun lists the original organisation's repositories, not yours, unless you change that constant. Replace or remove those two files in a fork.

`make scan-secrets` also changes nothing. It lists every tracked regular text file that contains text shaped like one of eight credentials (GitHub tokens and personal access tokens, OpenAI-style and Google API keys, private key headers, Slack tokens and AWS access key ids), as `path:line: pattern-name`, and never prints the matched text. It exits 0 when nothing matches, 1 on a finding or a failure and 2 on a bad argument. It searches the current tracked files only, not history, and a short fixed list cannot prove that a repository holds no secrets. It is not part of `make verify` or `make bootstrap`.

## 5. Add a repository

```
make add-repo-steps REPO_NAME=<name> REPO_URL=<url>
```

`make add-repo-steps` changes nothing: it only prints the steps that add a repository as a submodule under `src/<name>`. It first checks that the name is one path component (letters, digits, `.`, `_` and `-`, starting with a letter or digit), that the address is `https://...`, `ssh://...` or `git@host:path` and uses only letters, digits and the punctuation characters listed in the header of `scripts/add-repo-steps.sh`, and that `src/<name>` does not exist and is not listed in `.gitmodules` or in the index. When a check fails it prints one line and exits 1; a bad option or a wrong argument count exits 2. When all checks pass it prints three numbered steps: `git submodule add`, `make verify`, and a `chore:` commit of `.gitmodules` and the new path. Run them yourself, in order, and stop at the first one that fails. The helper runs only read-only git commands and never adds, stages or commits, so nothing is added until you run step 1.
