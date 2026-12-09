# Spec: compas router friction (HellFireAE/conductor-engine#38)

Source of truth: GitHub issue HellFireAE/conductor-engine#38 (priority: medium).

## Overview
The compas router (config/.claude/hooks in HellFireAE/HellFireAE, installed at ~/.claude/hooks/hfae and pinned 86751b7) blocks ordinary main-thread work and track bootstrap. #38 names three friction points: (A) unknown labels are refused, (B) a new label cannot take the Teacher seat, (C) refusals do not say how to unblock. Requirements 1, 2 and 3 map to A, B and C.

## Relation to #27
#27 owns Teacher verdict registration, phase-buffer stalls and the missing Plan/Explore agent types. This track does not change them. Cross-link only: comment on #27 when this lands.

## Functional requirements
1. (A) A TRACK marker for a label not yet in session state registers the label, validated by the existing label regex in compas.sh (LABEL_RE), and starts it at explore, instead of refusing "unknown label".
2. (B) The Teacher seat may be dispatched in explore and in a freshly registered label to lock a plan, label an issue, or grade, before any student has written anything.
3. (C) Main-thread dispatch refusals name the unblocking `next:` step.
4. The existing maintainer phase subcommand keeps working for current callers.
5. A backtick code span inside a quoted heredoc body is read as a phase change by the child guard, which is a false positive. A newline must count as a command separator for the phase, reset and learning guards, so each guard matches at command position only.

## Acceptance criteria
- A new label dispatches with no manual registration step (req 1).
- The Teacher plan lock works on a new label (req 2).
- Each main-thread dispatch refusal states its unblocking step, covered by tests in compas.test.sh (req 3).
- The maintainer phase subcommand still passes its existing tests (req 4).
- A heredoc body that quotes a guarded command is not refused, and the same command at command position still is (req 5).
- Quarantine stays human-reset only; strikes and model-tier rules are unchanged.
- compas.test.sh covers requirements 3 and 5. router.sh is out of scope because it is the unwired predecessor of compas.sh.

## Out of scope
Gut-based archive confirmation and issue-link delegation (design input on #38, tracked separately); changing quarantine rules; everything owned by #27. Child-dispatch refusals, state checks, and the label-lock, quarantine, bad-state and strike refusals keep their current text and are follow-up work.
