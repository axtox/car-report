---
name: android-scrum-delivery
description: Use for every Car Report backlog task. Enforces definition of ready, TDD, minimal implementation, flavor-aware verification, and explicit task completion for Android work.
---

# Android Scrum delivery

## Before editing

1. Read `AGENTS.md`, `docs/DEVELOPMENT.md`, and `docs/ARCHITECTURE.md`.
2. Convert the task into one observable outcome and a finite set of acceptance checks.
3. Verify scope across `foss`, `full`, database compatibility, permissions, and resources.
4. Ask one focused question if a decision changes product behavior, user data, security,
   compatibility, or supported Android versions.
5. Do not ask about ordinary internal implementation choices when one repository-consistent
   option is already clear.

## TDD loop

1. Locate the legacy behavior or closest reusable implementation.
2. Add the smallest characterization or acceptance test that fails for the requested reason.
3. Run only that test.
4. Implement through existing boundaries or add the smallest boundary required by the test.
5. Run the focused test, then affected module/flavor checks, lint, and device behavior.
6. Inspect the diff for unrelated changes and remove temporary scaffolding.

## Completion

Report:

- Outcome and files/symbols changed.
- Tests that failed before and passed after, plus exact harness commands.
- Both-flavor status.
- Checks not run and why.
- Remaining compatibility, performance, or product risk.

Do not call a task complete while a required check fails or while an approval-dependent choice is
still unresolved.
