# Specification: TypeScript (Playwright) code styleguide

## Overview

This track adds a TypeScript code styleguide pack to the conductor engine, tuned for Playwright end-to-end tests. It follows the existing stack-pack pattern in `conductor-engine/code_styleguides/` (`python.md`, `shell.md`, and so on). The pack is opt-in: it applies only when a project names it in its `## Quality gates`.

The primary source for core TypeScript conventions is the Google TypeScript Style Guide, https://google.github.io/styleguide/tsguide.html. This spec and the resulting guide summarise that source and cite it. They do not reproduce its text.

The Playwright section draws on the Playwright best-practices page, https://playwright.dev/docs/best-practices, plus https://playwright.dev/docs/test-fixtures and https://playwright.dev/docs/test-annotations. Rules found in neither Google nor Playwright docs are labelled "House rule" in the guide.

Scope is style only. No lint or CI gate is added in this track.

## Functional Requirements

### Core rules

The guide covers these topics, each as a short actionable rule:

- Naming: UpperCamelCase for classes, interfaces, types, enums, decorators, type parameters, and TSX component functions; lowerCamelCase for variables, functions, methods, properties, and module namespace imports (`import * as fooBar`); use modules, not namespaces; CONSTANT_CASE for true module-level constants.
- Types: avoid `any`; prefer `unknown` and narrow it before use.
- Exports: prefer named exports over default exports.
- Declarations: use `const` by default and `let` only when reassignment is needed; do not use `var`.
- Immutability: mark properties `readonly` when never reassigned outside the constructor.
- Null versus undefined: either `undefined` or `null` may denote absence, with no general preference; follow what the API returns (`Map.get` gives `undefined`, `getAttribute` gives `null`); no `|null` or `|undefined` in type aliases.
- Error handling: throw `Error` objects, not strings or plain objects; do not swallow errors silently; narrow caught errors from `unknown`.
- Documentation: JSDoc on exported symbols, with a summary line that describes behaviour.

### Playwright section

The guide covers these Playwright-specific rules:

- Locators: prefer role- and label-first locators (`getByRole`, `getByLabel`, then `getByText` or `getByPlaceholder`); use `getByTestId` only when semantic locators are not practical.
- Waits: no fixed sleeps (`waitForTimeout`), a house rule; rely on auto-waiting and web-first assertions.
- Assertions: use web-first assertions (`expect(locator)` with auto-retry), not one-shot reads followed by plain `expect` on values.
- Fixtures: prefer Playwright fixtures (test-fixtures page); avoiding module-level globals and shared mutable state is a house rule.
- Page objects: keep them thin. They wrap locators and user actions, and hold no assertions (house rule; the Playwright page-object docs example asserts inside a method).
- Isolation: each test starts from a clean browser context and does not depend on the order or outcome of other tests.
- Tags: use tags to group and filter tests (test-annotations page; for example `@smoke`).
- Trace and retry policy: record a trace on first retry (best-practices page); enabling retries in CI only is a house rule.

### Checklist

The guide ends with a short checklist that the Teacher can audit against a diff. Each item is yes or no.

## Non-Functional Requirements

- The guide is concise. Target fewer than 200 lines.
- Each rule states what to do. Where useful, it adds one line on why.
- Each rule is checkable by reading code. No rule depends on tooling that the engine does not ship.
- Wording is original. Quotations are limited to identifiers and API names.
- The guide is stack-agnostic in tone where possible. It names Playwright only in the Playwright section.

## Acceptance Criteria

- `code_styleguides/typescript.md` exists in the engine repository.
- The file is linked from `code_styleguides/index.md` through a new table row in the existing format.
- The file cites the Google TypeScript Style Guide URL and the Playwright best-practices URL.
- The file ends with a checklist.
- The change touches only `code_styleguides/typescript.md` and `code_styleguides/index.md` in the engine repository.
- The change is style-only. It adds no lint config, no CI step, and no code.
- Teacher audit returns `VERDICT: PASS`.

## Out of Scope

- Adding ESLint, Prettier, or `tsc` configuration to any project.
- Adding a `typescript` gate to `workflow.md` or to any project's `## Quality gates`.
- Flutter, Python, or shell packs. These already exist and are not changed.
- Copying the text of the Google guide or the Playwright docs into the repository.
- Rewriting the `index.md` table format.
