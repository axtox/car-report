# Development harness

## Installed local toolchain

The harness uses the official Android CLI and finds the machine-local installations without
putting a personal SDK path into tracked files.

- Android Studio 2026.2.2
- Android CLI 1.1
- Android SDK platform, build tools, platform tools, emulator, and medium-phone AVD
- Stable emulator/platform API 36 plus transitional SDK 28 for legacy characterization
- Temurin JDK 8 for the legacy baseline and Temurin JDK 17 for the rewrite
- First-party Google skills under `.agents/skills`

`local.properties` is generated locally and remains ignored.

## Commands

Run commands from the repository root.

```powershell
# Diagnose Java, SDK, adb, emulator, Gradle wrapper, and AVD readiness.
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 doctor

# Install or repair the expected SDK components and AVD.
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 bootstrap

# Focused verification.
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 unit
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 lint
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 build

# Instrumented/device verification and launch.
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 emulator
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 configure-device
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 prepare-device
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 device
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 run -Flavor foss

# Validate Gherkin/TestOps traceability or run the Playwright-like Android journeys.
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 catalog
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 architecture
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 e2e -Flavor foss

# Select the smallest capable agent/model for a backlog task.
powershell -ExecutionPolicy Bypass -File .\tools\route-android-task.ps1 `
  -Task "Write characterization tests for CSV import"

# Start one isolated task worktree and read the workflow stage guide.
powershell -ExecutionPolicy Bypass -File .\tools\workflow-harness.ps1 guide `
  -Mode feature-tdd -Stage test-first
powershell -ExecutionPolicy Bypass -File .\tools\workflow-harness.ps1 start `
  -TaskId CR-123 -Title "Add fuel summary and tests" -Mode feature-tdd

# Show the files and ready message for one tested commit; never commits automatically.
powershell -ExecutionPolicy Bypass -File .\tools\workflow-harness.ps1 commit-plan `
  -TaskId CR-123 -Mode feature-tdd -CommitMessage "Add fuel summary state" -AsJson
```

Use `-Flavor foss`, `-Flavor full`, or omit the default `-Flavor all` on verification commands.
Launch accepts one flavor only.

`bootstrap` and `configure-device` configure the emulator's Latin IME once. Run
`configure-device` again only after recreating the AVD or if validation reports that the IME drifted.
Normal test runs do not enumerate, enable, disable, or switch input methods.

`prepare-device` validates and resets the remaining deterministic test environment from
[`android-test-environment.json`](../.github/android-test-environment.json): API 36, the
`medium_phone` profile dimensions, English-US app locale, portrait orientation, disabled
animations, and the configured Latin keyboard IME. It clears app data when requested and records
the observed device state in
`build/reports/android-test-environment.json`. The `device` and `e2e` actions call it
automatically. `run` intentionally preserves interactive user state.

GitHub Issues is the task board. A planning session refines epics/features and creates ready task
issues through MCP. Each implementation task receives a `task/CR-<number>-<short-title>` branch and
a separate Copilot session/worktree. The task stays in the same session through review fixes, while
the planner session may start the next independent task. See [WORKFLOW.md](WORKFLOW.md) for the
legacy-characterization and feature-TDD modes, approval-gated commits, evidence commands, PR
creation, and completion gate.

## Rewrite baseline

The bootstrap keeps SDK 28 only so agents can characterize and replace the current app with
working regression tests. New development targets the table below.

| Component | Baseline |
| --- | --- |
| Android Gradle Plugin | 9.5.x |
| Gradle | 9.6.x |
| JDK / Java compatibility | 17 |
| Kotlin | 2.4.x |
| KSP | 2.3.x |
| Compose BOM | 2026.09.x |
| Hilt | 2.59.x |
| Room 3 | 3.0.x (`androidx.room3`) |
| Navigation 3 | 1.2.x |
| WorkManager | 2.12.x |
| DataStore | 1.3.x |
| Compile/target SDK | 36, with 37 evaluated when available |
| Minimum SDK | Pending explicit product decision |

The generated modern template currently requests API 37, but the installed Android CLI could not
resolve an API 37 platform package during setup. The executable baseline is therefore API 36, which
also satisfies the current Google Play requirement.

`shortcut: use API 36 because the API 37 platform package is unavailable from the installed
SDK repository; re-evaluate whenever tooling is refreshed.`

The current minimum SDK is 15. The first toolchain backlog task must ask for and record a product
decision before raising it; Android's current empty Compose template defaults to 24.

## Current verification baseline

- The retired JCenter color picker was replaced with a native RecyclerView palette.
- FOSS and full debug builds pass.
- The recurrence characterization suite runs as six local JVM tests in each flavor.
- The existing instrumented suite runs as ten tests in each flavor on the API 36 emulator.
- Lint passes for both flavors. Legacy missing translations remain visible as warnings.
- The FOSS app installs, launches, and renders the replacement color picker on Android 16.

`doctor` means the machine toolchain is ready. Each approved commit requires passing focused tests,
the unit suite, and a build. Final review also requires lint plus applicable integration, device,
E2E, and catalog gates.

## Testing strategy

The existing suite is almost entirely instrumented, because it predates a meaningful local JVM
test layer. The rewrite adds:

- JUnit 4 local tests for pure domain, codec, state, and repository-contract behavior.
- Coroutine tests for ViewModels, use cases, and workers.
- Fake repositories and adapters before mocks.
- Room migration and schema tests with real SQLite on an emulator.
- Compose behavior tests with semantic assertions and state restoration.
- UI input contracts in `qa/ui-input-contracts.json`; a number-only field is tested for rejected
  input at the UI boundary rather than invented downstream validation.
- A small set of device journeys; UI Automator only where notifications or system UI require it.
- Lint and separate `fossDebug`/`fullDebug` builds for every shared-code change.

Keep deterministic business tests on the JVM. Use emulator tests only for Android framework,
database-engine, permission, WorkManager, notification, storage, or navigation integration.

## Skill maintenance

Project-local first-party Android skills were installed with:

```powershell
& "$env:USERPROFILE\.android\bin\android-cli.exe" skills add <skill> `
  --project . --agent github-copilot
```

Update them without replacing project-specific skills:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 refresh
```

Before delegating an Android task, run or follow
[AGENT-ROUTING.md](AGENT-ROUTING.md). The custom agents prefer an economy model for bounded work,
a balanced model for ordinary implementation, and a deep model only for data, migration, sync,
architecture RFC/ADR, security, or release review. Users select only `Car Report Legacy` or
`Car Report Feature`; the specialist model routing stays internal. Architecture questions route to
the hidden `android-architect`, which compares RFC proposals, creates the user's accepted ADR, and
updates the domain glossary without accepting decisions automatically.

Curated Google skills: `android-cli`, `agp-9-upgrade`,
`migrate-xml-views-to-jetpack-compose`, `testing-setup`, `navigation-3`,
`jetpack-compose-performance`, `android-intent-security`, and `android-permissions-security`.

Community skill bundles were reviewed but not vendored: the first-party set covers this migration
with lower duplication and clearer update provenance.
