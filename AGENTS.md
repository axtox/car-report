# Agent guide

Read this file and [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) before changing the project.

## Repository state

Car Report is an archived, legacy Java/XML Android application undergoing a full,
behavior-preserving Kotlin/Jetpack rewrite. The existing app supports two product flavors:

- `foss`: Dropbox, WebDAV, local backup, import/export, reminders, reports, and vehicle data.
- `full`: everything in `foss` plus Google Drive synchronization.

The legacy implementation is still the behavior reference until a replacement slice has passed
its characterization and migration tests. Do not delete it early.

## How to work

1. Use GitHub Issues as the current board and
   [docs/WORKFLOW.md](docs/WORKFLOW.md) for the mode, session, worktree, test-first, and PR lifecycle.
   Select `Car Report Legacy` for characterization or `Car Report Feature` for ideas/TDD delivery.
   The entry agent starts from one ready `CR-<issue-number>` task or delegates discovery/decomposition
   to the internal `android-planner`. Use [docs/TASK-TEMPLATE.md](docs/TASK-TEMPLATE.md) if a task is
   underspecified.
   Every issue covers one feature and uses the unified Summary, User use cases, Specification,
   Test cases, Scope, and Author footer. Active issues are assigned to `@axtox`; historical records
   credit the original author but assign only a valid collaborator. `android-planner` owns backlog
   writes; each update includes the canonical title and explicit assignees, then is verified with
   `issue_read`. The feature flow is idea discussion, issue, reviewed test cases, RFC proposal/ADR
   architecture selection when needed, then implementation.
2. Ask before editing when data compatibility, user-visible behavior, flavor scope, security, or
   minimum Android version is genuinely undecided.
3. Test first. Record a passing legacy characterization test or the expected failing new-feature
   test, implement the smallest complete change, and verify the relevant flavor or both flavors.
4. Classify work through [docs/AGENT-ROUTING.md](docs/AGENT-ROUTING.md) so simple work uses an
   economy route and data/security/release work gets the required review.
5. Production work must run in a `task/CR-<number>-<short-title>` branch in a dedicated task
   session/worktree. Record test-first evidence before implementation.
6. Build coherent commit candidates, then show the user the exact diff and prepared commit message.
   Never commit until the user explicitly approves the candidate. Run focused tests, unit tests,
   and a build after the final edit for every commit.
7. Run lint and applicable integration, device, E2E, and catalog checks only when the feature is
   ready for review, then rerun them after review fixes.
8. Use the repository harness instead of recreating setup commands.

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 doctor
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 unit
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 device
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 run -Flavor foss
```

## Knowledge map

- [Architecture and reusable code](docs/ARCHITECTURE.md)
- [Domain glossary](docs/DOMAIN-GLOSSARY.md)
- [ADR decisions and templates](docs/adrs/README.md)
- [RFC proposal catalog and templates](docs/rfcs/README.md)
- [Toolchain and testing](docs/DEVELOPMENT.md)
- [Regression and TDD strategy](docs/TEST-STRATEGY.md)
- [Delivery modes, board, session, branch, and PR workflow](docs/WORKFLOW.md)
- [Gherkin catalog](qa/README.md)
- [Rewrite backlog slices](docs/REWRITE-BACKLOG.md)
- [Scrum task contract](docs/TASK-TEMPLATE.md)
- [Copilot behavior](.github/copilot-instructions.md)
- [Efficient agent and model routing](docs/AGENT-ROUTING.md)
- [Repository agents](.github/agents/)
- [Installed and project-specific skills](.agents/skills/)

## Definition of done

- Acceptance criteria are satisfied without unrelated behavior changes.
- A new behavior has a failing-then-passing test or a documented characterization test.
- Test-first evidence, branch, and issue/PR identity match the selected workflow mode.
- Required unit tests, flavor builds, lint, and device tests succeed.
- Every commit was based on user-approved files and a green focused/unit/build candidate.
- Required review-only integration, device, E2E, and catalog checks succeeded when applicable.
- Both flavors remain buildable when shared code changes.
- Database, CSV, backup, sync, reminder, or permission changes include compatibility tests.
- The final report names commands run, what was not checked, and any remaining risk.
- Production code follows the dependency rule and SOLID/DDD/Ponytail guidance in
  [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md); no layer or abstraction exists without a real
  boundary, invariant, flavor, migration, or reuse requirement.
- Material domain terms and architecture choices are linked from the issue to the glossary and ADR
  catalog; RFCs are proposal context only, with no inferred historical rationale presented as fact.
- The user approved and merged the PR before the task is marked done.
