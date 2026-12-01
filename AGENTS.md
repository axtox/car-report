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

1. Start from one ready backlog task. Use
   [docs/TASK-TEMPLATE.md](docs/TASK-TEMPLATE.md) if the task is underspecified.
2. Ask before editing when data compatibility, user-visible behavior, flavor scope, security, or
   minimum Android version is genuinely undecided.
3. Test first. Add a focused failing test, implement the smallest complete change, and verify the
   relevant flavor or both flavors.
4. Classify work through [docs/AGENT-ROUTING.md](docs/AGENT-ROUTING.md) so simple work uses an
   economy route and data/security/release work gets the required review.
5. Use the repository harness instead of recreating setup commands.

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 doctor
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 unit
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 device
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 run -Flavor foss
```

## Knowledge map

- [Architecture and reusable code](docs/ARCHITECTURE.md)
- [Toolchain and testing](docs/DEVELOPMENT.md)
- [Regression and TDD strategy](docs/TEST-STRATEGY.md)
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
- Required unit tests, flavor builds, lint, and device tests succeed.
- Both flavors remain buildable when shared code changes.
- Database, CSV, backup, sync, reminder, or permission changes include compatibility tests.
- The final report names commands run, what was not checked, and any remaining risk.
