# Copilot instructions

## Project contract

- This is a legacy Java/XML Android app being replaced with Kotlin and Jetpack Compose.
- Treat the rewrite as behavior preservation, not a product redesign.
- Preserve both `foss` and `full` flavors. Google Drive code and dependencies belong only in
  `full`; the other synchronization paths must remain available in `foss`.
- Prefer the existing architecture and reusable domain logic while a feature still runs in the
  legacy code. Do not copy provider/cursor or UI plumbing into the new architecture.
- Read [AGENTS.md](../AGENTS.md), [docs/ARCHITECTURE.md](../docs/ARCHITECTURE.md), and
  [docs/DEVELOPMENT.md](../docs/DEVELOPMENT.md) before implementing a task.
- Read [docs/AGENT-ROUTING.md](../docs/AGENT-ROUTING.md) and load
  `efficient-agent-routing` for every task.
- Load a matching skill from `.agents/skills` when one exists.

## Task protocol

1. Restate the requested outcome and inspect all affected callers, tests, resources, and flavor
   overrides.
2. Follow [docs/WORKFLOW.md](../docs/WORKFLOW.md). Use GitHub Issues for the board, `android-planner`
   internally for idea/refinement/decomposition, and one implementation session/worktree per ready
   task. The only user-facing entries are `Car Report Legacy` and `Car Report Feature`.
   Issues use one feature, a ≤50-character feature name, the unified SDD body, and linked
   `CR-AREA-NNN` test IDs. Active issues are assigned to `axtox`; historical records keep the
   original author in the footer and remain unassigned unless that author is a collaborator.
   Backlog issue writes belong to `android-planner`. Existing-issue writes include the canonical
   title and explicit assignees, then require a live readback after MCP completion.
   UI negative tests reflect the field's actual input constraints and prepared emulator IME.
   New or materially changed domain terms require glossary context in the issue. Architecture
   decisions require an accepted ADR link before implementation; the `android-architect` compares
   RFC proposal alternatives after tests and the user chooses.
   The required feature flow is: idea discussion, feature issue, reviewed test cases, architecture
   RFC/ADR selection when needed, then implementation.
3. Treat a task as not ready when acceptance criteria, data compatibility, flavor scope, or
   platform behavior is ambiguous. Ask one focused question before editing.
4. If more than one materially different implementation affects user data, public behavior,
   security, or migration risk, present the two options and recommend one.
5. Production work must use a `task/CR-<number>-<short-title>` branch. Record a passing legacy
   characterization test or the expected failing new-feature test before production edits.
6. Make the smallest complete change, then run focused tests followed by the relevant flavor,
   lint, and emulator checks.
7. Split work into coherent commit candidates. Before every commit, run focused tests, unit tests,
   and a build; show the exact files and generated message; wait for explicit user approval. Never
   auto-stage unrelated files or auto-commit.
8. Run lint and applicable integration, device, E2E, and catalog gates when the feature is ready
   for review, not on every commit.
9. Create the PR through GitHub MCP with the repository template, wait for the user's approval and
   merge, and add the merged PR ID/URL to the task. Do not merge automatically.
10. Do not mark a task done with a failing required check, unhandled migration path, or unexplained
   behavior change.

## Token and context discipline

- Route to the smallest capable agent/model. Deep reasoning is reserved for data, migration, sync,
  security, and release risk, or for bounded escalation after a cheaper route fails.
- P0 test design uses `android-test-architect`; routine fixture and test implementation stays with
  `android-test-engineer`.
- Prefer CLI/scripts for deterministic operations and return filtered results instead of raw logs.
- Use targeted symbol/range reads; do not repeatedly scan or summarize the same files.
- Reuse architecture, Gherkin, and traceability documents as indexed context.
- Delegate only bounded independent work and never duplicate a delegated search.
- Keep user-facing output concise but complete; never compress away failed checks, compatibility
  risk, or the next required action.

## Target architecture

- Start as a single app module. Add modules only when a completed feature requires an actual
  dependency boundary.
- Follow the Onion/Clean Architecture dependency rule in
  [docs/ARCHITECTURE.md](../docs/ARCHITECTURE.md): `app`/`feature` -> `application` -> `domain`, while
  `data`/`platform` implement application ports. Domain code has no Android, Room, Hilt, UI, network,
  or storage dependency.
- Use Kotlin, coroutines/Flow, Compose Material 3, state-owning ViewModels, repository interfaces,
  Room, Hilt, Navigation 3, WorkManager, and DataStore.
- Apply SOLID, meaningful DDD values/invariants, and clean code. Load `ponytail`; do not add
  forwarding layers, generic bases, repositories-per-entity, event buses, or mapping frameworks
  without a tested compatibility or dependency boundary.
- Put deterministic business rules in pure Kotlin. Keep Android framework objects at the edges.
- Prefer fake implementations over mocks for repository and sync contracts.
- Do not perform database work on the main thread.
- Never use `fallbackToDestructiveMigration`. Preserve and test every historical database upgrade.
- Preserve CSV compatibility, calculation/report results, reminders, backup/restore behavior, sync
  semantics, translations, and resource behavior.

## Commands and quality gates

- Use `tools\android-harness.ps1` for setup, build, tests, lint, emulator, and launch commands.
- Use the Gradle wrapper, never a system Gradle installation.
- Do not run Gradle `clean`; use targeted tasks and incremental builds.
- For a normal task, run:
  - `powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 unit`
  - `powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 lint`
  - `powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 build`
- Device behavior requires `device`; UI journeys also require an emulator smoke test with `run`.
- Run both flavors unless the task explicitly and safely targets one flavor.
- Use `tools\workflow-harness.ps1` for branch isolation, test-first evidence, review verification,
  approval-gated commit candidates, review verification, PR body generation, and post-merge
  completion.

## Safety

- Never commit signing material, API credentials, account data, generated databases, APKs, AVDs, or
  local SDK paths. `local.properties` and secrets stay untracked.
- Do not weaken exported-component, storage, backup, network, or permission protections to make a
  build pass.
- Keep user data migration and destructive operations behind explicit, tested behavior.
- Explain any intentional compatibility drop and obtain user approval before implementing it.
