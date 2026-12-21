# git-orchestrator

Personal environment orchestrator. Manages project submodules, tracks daily work against an issue tracker, and records architectural decisions.

## Tags

Standard tags for Daily Log line items and commit message types:

| Tag | Purpose | Example |
|-----|---------|---------|
| `feat` | New feature or functionality | Add dark mode toggle to navigation |
| `fix` | Repair a bug or error | Correct off-by-one error in pagination |
| `bug` | Synonym for Fix; use when emphasising a defect | Patch memory leak in event listener teardown |
| `chore` | Routine maintenance with no code impact | Update .gitignore to exclude build artifacts |
| `docs` | Documentation only | Update README with local setup instructions |
| `style` | Formatting with no logic change | Normalise indentation across stylesheet |
| `refactor` | Restructure without fixing or adding | Extract authentication logic into dedicated module |
| `perf` | Performance improvement | Replace synchronous file reads with async equivalents |
| `test` | Add or correct tests | Add unit tests for form validation edge cases |
| `infra` | Infrastructure or DevOps config | Update GitHub Actions Node version to 20 |

## Relationships

- A **Project** is mounted under `src/<repo-name>` and has its own git history and branch strategy
- A **Sub-submodule** lives inside a Project and has its own remote, branch rules, and PR workflow (see ADR 0005)
- A **Work Item** appears in the **Daily Log** when work is in-progress or complete
- A **Work Item** appears in the **Backlog** (the external issue tracker — no local file mirrors it, see ADR 0008) when planned but not yet started
- Each line item in a **Daily Log** carries a **Tag** that becomes the commit type
- An **ADR** covers orchestrator-level decisions only; project-level decisions live in `src/<repo-name>/docs/adr/`
- **ARCHITECTURE.md** is the living structural map; ADRs are the immutable log of why it got there
- An **Issue** on the orchestrator's GitHub repo is the preferred AI-automation surface; the external issue tracker remains source of truth
- A **Gateway** is a running instance of the openclaw gateway software; agent compute runs locally on the same headless machine, with Tailscale serve reachable for control-plane clients only (e.g. the openclaw phone app), not remote agent compute
- **wanda** is the dedicated no-sudo service account hosting the openclaw-scoped Gateway, workspace-rooted at the orchestrator (`userspace` under the owner account's home directory); it can read but not write into the Hermes Operator's workspace (see ADR 0007)
- **cosmo** is the dedicated no-sudo service account hosting the hermes-scoped Gateway, workspace-rooted at `src/HellFireAE` only, with no access outside it (see ADR 0007)
- **lms** is the dedicated no-sudo service account on wanda-box running the shared LM Studio (ROCm) chat/vision inference server; it has no ACL access into `userspace` at all, and **wanda**/**cosmo** call it only as an HTTP client over loopback (see ADR 0007)
- **desktop** is a physical machine (RTX 3080, native CUDA) hosting TTS (faster-qwen3-tts) and STT (faster-whisper) reachable by wanda-box over the tailnet (see ADR 0007); it is where `userspace` (openclaw's workspace) is checked out today, while `src/HellFireAE` (hermes' workspace) currently runs on a separate machine (9070 XT) — the goal is to consolidate both onto one machine, so this split is transitional, not a settled architecture (topology reconciliation with ADR 0007 deferred)
- `userspace`'s root-level `config/` (planned) is the git-based backup/seed source for **desktop**: both openclaw's own config and Jon's personal Ubuntu dotfiles (shell, git, ssh), plus the openclaw service account's `/home/openclaw/.openclaw` (Tailscale serve config) — kept separate from `src/HellFireAE`'s own `config/` Stow packages, which back up hermes' machine

## Example

Seeding today's Daily Log from the template, completing a work item, and committing:

```markdown
# YYYY-MM-DD

## your-username/your-project

### [PROJ-42] Example Work Item Title

- [x] feat: Add feature A `a3f9c12`
- [x] fix: Correct edge case in B `b7e2d45`
- [ ] chore: Clean up legacy code
```

Commit for the completed items:
```
feat: Add feature A
```

## HITL Task Classification

AI agents classify every task node into one of three types before acting:

| Type | Name | Meaning |
|------|------|---------|
| `[HOOTL]` | Autonomous | High confidence, deterministic outcome. AI executes without prompting. |
| `[HITLFE]` | Human Required | AI does all prep work, then pauses for human approval before proceeding. |
| `[HIC]` | Human Offloaded | Task requires human creativity, judgment, or empathy. AI surfaces the task and waits. |

### Human Oversight Spectrum

| Model | Role of Human | Speed | Risk | Use Case |
|-------|--------------|-------|------|----------|
| **HITL** | Active reviewer | Slower | Low | High-stakes, high-nuance (e.g., medical, legal, architectural decisions) |
| **HOTL** | Supervisor | Fast | Medium | Real-time monitoring (e.g., customer support, content moderation) |
| **HOOTL** | Auditor (after-the-fact) | Fastest | High | High-volume, low-risk (e.g., spam filtering, log classification) |

This repo operates primarily in **HITL** mode for consequential decisions and **HOOTL** mode for routine automation. `[HITLFE]` is the explicit HITL gate; `[HIC]` is a human-only lane where AI does not attempt the task at all.
