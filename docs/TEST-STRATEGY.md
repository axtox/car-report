# Regression and TDD strategy

## Goal

The modernization may change from Java/XML to Kotlin/Compose, but it must not silently change
what the app does. The regression system therefore has two separate guarantees:

1. Every known behavior has a stable Gherkin scenario and traceability entry.
2. Every production slice is changed only after its affected scenarios have executable evidence.

No test suite can prove mathematically that an application has "100% correct behavior." The
practical release target is 100% catalog coverage and 100% automated release scenarios, supported by
unit, integration, device, and black-box journey evidence.

## Test pyramid

| Layer | Tool | Purpose | CI output |
| --- | --- | --- | --- |
| Unit | JUnit 4 | Pure calculations, codecs, recurrence, validation, state, ViewModels/use cases | Gradle JUnit XML |
| Integration | Room/SQLite, ContentProvider, fake repositories, local/fake network servers | Migrations, transactions, CSV/backup atomicity, provider contracts | Gradle JUnit XML |
| Native UI | Espresso on legacy Views and Compose tests after rewrite | Screen state, semantics, validation, navigation, state restoration | Instrumented test XML |
| Black-box E2E | Maestro 2.13 | Installed APK, onboarding, CRUD, navigation, permissions and system UI | Maestro JUnit XML, screenshots, logs |

Playwright is not the native Android framework here: its Android support targets Chromium/WebView.
Maestro is the closest Playwright-like YAML workflow for native Android and does not add a test
dependency to the application. The harness disables telemetry and never invokes Maestro's optional
AI analysis, so local E2E execution does not create an additional model or API-cost path. Espresso
remains the preferred layer for deterministic screen-level tests; Maestro is deliberately limited
to a small number of high-value journeys.

## Gherkin and TestOps

- [qa/features](../qa/features/) is the canonical product-behavior catalog.
- `@CR-AREA-NNN` is the stable TestOps identity.
- `qa/traceability.json` maps each scenario to the executable layer and CI gate.
- JUnit XML is the portable result format for GitHub, Azure DevOps, and most TestOps products.
- The catalog is vendor-neutral; vendor IDs and uploads can be added later without renaming tests.
- A test method or Maestro flow must carry the matching scenario ID in its name, tag, or source
  metadata.

The normal catalog command verifies syntax, unique IDs, required tags, traceability, and implementation
paths. The release form blocks every `@planned` scenario:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 catalog
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 catalog -ReleaseCatalog
```

## TDD rule for rewrite tasks

Before changing a production slice:

1. Select its Gherkin scenarios or add a missing scenario.
2. In `legacy-characterization`, add a passing characterization test for the existing result. In
   `feature-tdd`, add an acceptance test that fails for the expected missing behavior.
3. Record the required first result, then implement the replacement or feature behind the smallest
   compatible boundary.
4. Keep legacy and replacement implementations comparable until the test set is green.
5. Run the affected JVM/integration/UI/E2E gates and both flavors.
6. Mark the scenario `@automated`, add traceability, and only then remove the legacy path.

For data-loss-sensitive work, add a rollback test as part of the same task. A green compile is not a
characterization result.

## Commit and review cadence

Tests are tiered to the decision being made:

| Moment | Required evidence |
| --- | --- |
| Before each commit | Affected focused test, fast JVM/unit suite, and both-flavor build |
| Feature ready for review | The same fast gates on the final committed tree, lint, and applicable integration tests |
| Android behavior ready for review | Instrumented/device evidence and Maestro only for a high-value journey |
| Catalog changed | Feature-catalog validation and scenario traceability |

`workflow-harness.ps1 commit-plan` refuses to approve a commit when code changed after any required
check and never creates the commit itself. The user reviews the exact diff and message before the
agent commits.

Draft pull requests run the fast CI job. Integration/device/E2E jobs run when the PR is marked ready
for review, on scheduled runs, and on protected-branch/tag events. This keeps feedback fast without
making every approved commit wait for the emulator-heavy suite.

## External synchronization

PR CI must remain hermetic:

- WebDAV: local fake server.
- Dropbox: provider/client fake plus HTTP/protocol contract tests.
- Google Drive: fake client; full-flavor packaging assertions.
- Live account journeys: scheduled or manually dispatched workflow using dedicated protected test
  accounts, never required for fork PRs.

Do not put provider tokens, account IDs, exported databases, screenshots, or PII into test artifacts.

## GitHub Actions

[android-regression.yml](../.github/workflows/android-regression.yml) defines:

1. A fast job for routing/catalog self-tests, JUnit, lint, and both flavor builds.
2. An API 36 FOSS/full instrumented matrix.
3. A separate API 34 Maestro smoke matrix.
4. A release-tag catalog gate that requires every scenario to be automated.

The emulator jobs pin x86_64 Ubuntu, KVM setup, Android versions, action SHAs, and artifact paths.
Infrastructure failures are eligible for a retry; assertion failures are not.

The Maestro job is a harness smoke job until its first green execution is recorded in a clean
session. Promote it to a required branch-protection check after that run.

## Evidence retained

Upload:

- JVM and instrumented JUnit XML.
- HTML lint and test reports.
- Feature-catalog summary.
- Maestro JUnit XML, screenshots, recordings, commands, and logs.
- On emulator failure: logcat and emulator logs, with secrets redaction checked.

Artifacts are short-lived by policy and must not contain live account data.

## Token-efficient execution

Catalog parsing, diff inspection, traceability, checksums, SDK setup, reports, and emulator control
run through local scripts. Models spend context only on ambiguities, implementation, and risk
analysis. See [AGENT-ROUTING.md](AGENT-ROUTING.md) for the three model tiers and escalation rules.
