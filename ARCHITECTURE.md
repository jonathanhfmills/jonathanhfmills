# Orchestrator Architecture

This is a personal orchestrator repository. It owns planning, tracking, and tooling — not production code. All project code lives in git submodules under `src/`.

## Structure

```
orchestrator (main)
├── ARCHITECTURE.md   ← this file; living map of current system state
├── CONTEXT.md        ← domain relationships and examples
├── CONTEXT-MAP.md    ← bounded context index (multi-context repo)
├── GLOSSARY.md       ← canonical term definitions
├── LANGUAGE.md       ← rejected framings and behavioral rules
├── docs/
│   ├── adr/          ← orchestrator-level architectural decisions (immutable)
│   └── tasks/        ← daily work logs (YYYY-MM-DD.md)
└── src/
    └── <repo>/       ← one git submodule per project
```

## Orchestrator responsibilities

| Concern | Location |
|---------|----------|
| Forward planning | External issue tracker / GitHub Issues (see ADR 0008) |
| Daily work tracking | `docs/tasks/YYYY-MM-DD.md` |
| Architectural decisions | `docs/adr/` |
| Domain language | `GLOSSARY.md`, `LANGUAGE.md` |
| Submodule tracking | `src/<repo>/` pointer commits |
| AI agent governance | HITL classification (see ADR 0004) |

## Projects (submodules)

| Path | Remote | Branch |
|------|--------|--------|
| `src/HellFireAE/` | github.com:HellFireAE/HellFireAE.git | `retire-tasks-md` |
| `conductor-engine/` | https://github.com/HellFireAE/conductor-engine.git | pinned SHA (no `branch =`) |
| `src/Cosmo-and-Wanda/` | https://github.com/HellFireAE/Cosmo-and-Wanda.git | `main` |

## Quality gates

Run from the owning repo root. All pass before commit.

- `src/Cosmo-and-Wanda`: `./check.sh` (mypy --strict); `uv run pytest` (when a suite exists); `cd app && flutter analyze && flutter test`
- Shell: `shellcheck scripts/*.sh`
- systemd: `systemd-analyze verify config/systemd/*.service`
- Packs: `conductor/code_styleguides/{python,flutter,shell,systemd}.md`

## Commit flow

Innermost-first — commit and push from deepest submodule outward:

1. Sub-submodule (if any) → push contributor branch, open PR into `main`
2. After PR merges: project submodule → update sub-submodule pointer, push `main`
3. Orchestrator → update project pointer, push `main`

Reversing the order creates redundant pointer-update commits (see ADR 0001).

## Planning → execution pipeline

```
External tracker (source of truth) → Daily Log → commit
```

Work items live in the external issue tracker while planned; they enter the day's Daily Log when started, and close on lead-developer sign-off — not on commit (see ADR 0003, ADR 0008).

## ADR index

| ADR | Decision |
|-----|---------|
| [0001](docs/adr/0001-git-workflow.md) | Trunk-based workflow; submodules as isolation layer |
| [0002](docs/adr/0002-commit-convention.md) | `tag: Description` commit format |
| [0003](docs/adr/0003-task-tracking-in-root.md) | Planning centralised in orchestrator root |
| [0004](docs/adr/0004-hitl-task-classification.md) | HOOTL/HITLFE/HIC classification |
| [0005](docs/adr/0005-submodule-branch-strategy.md) | Feature branch → PR into `main` for sub-submodules |
| [0006](docs/adr/0006-local-dev-environment.md) | Docker stack + reverse proxy for local dev |
| [0007](docs/adr/0007-gateway-service-accounts.md) | wanda/cosmo/lms accounts on wanda-box host the gateways + LM Studio; TTS/STT run on a separate machine, desktop (RTX 3080) |
| [0008](docs/adr/0008-retire-tasks-md.md) | `TASKS.md` retired; planned work lives in the issue tracker only |
