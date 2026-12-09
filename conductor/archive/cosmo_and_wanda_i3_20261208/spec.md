# Spec: Import Gemini Takeout history into OpenClaw memory

Issue: [HellFireAE/Cosmo-and-Wanda#3](https://github.com/HellFireAE/Cosmo-and-Wanda/issues/3)

## Overview
Make the Gemini Apps history (Google Takeout `MyActivity.json`, 7,712 entries, 2025-07 to 2026-12) searchable from OpenClaw memory as per-day markdown.

## Decisions (user, 2026-12-08)
- One file per day, `memory/gemini/YYYY-MM-DD.md`. No conversation URLs. Daily-note shape: `# YYYY-MM-DD`, then `## HH:MM — topic` sections (times UTC).
- Attachments kept as `Attached: <name>` lines only (the binaries are not in the JSON).
- No secret or PII scrubbing.
- Follow the official docs: https://docs.openclaw.ai/reference/memory-config. The feelings seat fetches the page.

## Functional requirements
1. Converted output exists: 463 files under `agents/0-student/tmp/openclaw-import/memory/gemini/` (done; converter is a scratch script, not committed).
2. The layout is checked against the docs (extraPaths rules, file format, chunking and size limits, temporalDecay date source). Any mismatch is fixed in the converted files.
3. Files are copied into the OpenClaw workspace `memory/gemini/`, and `./memory/gemini` is added to `agents.defaults.memorySearch.extraPaths` (superseded by the 2026-12-08 decision in Decision log).

## Acceptance criteria
- A memory search for a known Gemini topic returns a `memory/gemini/*.md` hit.
- Temporal decay dates a result by its entry date, not the import date. If the docs say mtime is used, set file mtimes to the entry date.
- Only `./memory/gemini` is added to `extraPaths`; the existing `./memory/media` entry is kept. (Superseded by the 2026-12-08 decision in Decision log.)

## Out of scope
- Conversation grouping, summarising, scrubbing, attachment binaries.
- Committing the converter script or the raw `MyActivity.json`.
- Changes to `config/openclaw/openclaw.json.example` unless the user asks.

## Decision log
- 2026-12-08: No `./memory/gemini` entry added to `extraPaths`, because `memory/` is already a default search root. No `./memory/media` entry existed: the live config had `extraPaths` `["GLOSSARY.md","LANGUAGE.md","docs/adr"]`, so the requirement 3 premise was false. At the user's direction (user supplied the glob list and said "I trust your judgement to implement and test"), `extraPaths` was replaced by 15 object-form entries covering project docs: `{path: ".", pattern: "**/docs/**/*.md"}`, `{path: ".", pattern: "{ARCHITECTURE,CODE_OF_CONDUCT,CONTEXT,CONTRIBUTING,GLOSSARY,LANGUAGE,README,ROADMAP,SECURITY}.md"}`, plus 13 explicit `/workspace` entries. The 13 are explicit because a broad `/workspace/src` recursion tripped the watcher directory-count warning.
