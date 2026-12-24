---
name: android-scrum-delivery
description: Use for every Car Report backlog task. Enforces definition of ready, TDD, minimal implementation, flavor-aware verification, and explicit task completion for Android work.
---

# Android Scrum delivery

## Before editing

1. Read `AGENTS.md`, `docs/DEVELOPMENT.md`, and `docs/ARCHITECTURE.md`.
2. Read `docs/WORKFLOW.md`; use `android-planner` for ideas, refinement, and decomposition.
3. Convert the task into one observable outcome and a finite set of acceptance checks.
4. Verify scope across `foss`, `full`, database compatibility, permissions, and resources.
5. Ask one focused question if a decision changes product behavior, user data, security,
   compatibility, or supported Android versions.
6. Do not ask about ordinary internal implementation choices when one repository-consistent
   option is already clear.
7. Implement only a ready GitHub issue in a dedicated `task/CR-<number>-<short-title>`
   session/worktree.
8. Follow the sequence: idea discussion, feature issue, reviewed test cases, RFC proposal
   comparison and accepted ADR when architecture is needed, then implementation.
9. A ready feature includes the relevant domain summary and relative Markdown links to its accepted
   ADR. RFC proposal links are comparison context, not an implementation decision.
10. UI-negative cases must reflect the actual `inputType`, filters, validators, and lower-layer
   boundary. A character blocked by Android is tested as rejection, not as impossible validator
   input.
11. For a GitHub issue update, include the canonical title and complete assignee list, then read the
    issue back after the interactive MCP result. Continue the workflow after the readback.

## TDD loop

1. Locate the legacy behavior or closest reusable implementation.
2. In `legacy-characterization`, add the smallest passing characterization test. In
   `feature-tdd`, add the smallest acceptance test that fails for the expected missing behavior.
3. Record the result with `tools\workflow-harness.ps1 record-test`.
4. Run only that test.
5. Implement through existing boundaries or add the smallest boundary required by the test.
6. After the final edit for a coherent commit candidate, run the focused test, unit tests, and a
   build. Record checks and run `workflow-harness.ps1 commit-plan`.
7. Show the exact files and prepared message and wait for explicit user approval. Do not commit
   automatically. Use several coherent commits when that makes review clearer.
8. When the task is ready for review, run lint and applicable integration/device/E2E/catalog gates.
9. Record checks, inspect the diff for unrelated changes, and remove temporary scaffolding.

## Completion

Report:

- Outcome and files/symbols changed.
- Tests that failed before and passed after, plus exact harness commands.
- Both-flavor status.
- Branch, GitHub issue, and PR identity.
- Checks not run and why.
- Remaining compatibility, performance, or product risk.

Create the PR through GitHub MCP and wait for user approval and merge. Do not call a task complete
while a required check fails, the PR is open, or an approval-dependent choice is unresolved.
