Note: shipped via conductor-engine PR #33 and #36 (merged to main); plan predates ADR 0023/0024 (attempts replace strikes).

# Plan: TypeScript (Playwright) code styleguide

## Quality Gates

- Teacher audit (`VERDICT: PASS`) against `spec.md` acceptance criteria
- Engine diff touches only `code_styleguides/typescript.md` and `code_styleguides/index.md`
- Both source URLs cited; no verbatim copied passages
- Checklist present at the end of `typescript.md`

Work for the guide happens in `/home/jon/workspace/conductor-engine` on branch `seat-agents`. Commit there first, then bump the engine pointer in this repository only when the caller asks.

## Phase 1: Explore

- [x] Task: Find the convention in `/home/jon/workspace/conductor-engine/code_styleguides` (index table format, pack layout, opt-in wording, bullet style used by `python.md` and `shell.md`)
- [x] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 2: Execute

- [x] Task: Write `code_styleguides/typescript.md` (core rules, Playwright section, closing checklist; cite https://google.github.io/styleguide/tsguide.html and https://playwright.dev/docs/best-practices)
- [x] Task: Add the `typescript.md` row to `code_styleguides/index.md` in the existing format
- [x] Task: Link the track from `conductor/tracks.md` and confirm the track files in `conductor/tracks/typescript_styleguide_20261206/`
- [x] Task: Phase Verification & Checkpoint (Refer to workflow.md)

## Phase 3: Grade

- [x] Task: Teacher audit of the engine diff against `spec.md` acceptance criteria
- [x] Task: Address any audit findings inside `owns` only
- [x] Task: Phase Verification & Checkpoint (Refer to workflow.md)
