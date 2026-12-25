# Car Report regression catalog

The `features` directory is the source of truth for current application behavior. It is intentionally
portable Gherkin so that GitHub, Azure Test Plans, Testmo, Qase, Xray, or another TestOps system can
import or link it without making the application depend on that vendor.

Every `Scenario` or `Scenario Outline` has:

- One stable `@CR-AREA-NNN` identifier.
- One priority: `@P0`, `@P1`, or `@P2`.
- One flavor: `@both`, `@foss`, or `@full`.
- One or more layer tags: `@unit`, `@integration`, `@ui`, `@device`, `@system`, or `@contract`.
- One status: `@automated` or `@planned`.
- A matching entry in `traceability.json`.

## Linking test cases from issues

Issues reference only stable scenario IDs such as `CR-ONB-001`. Do not copy Gherkin into the issue.
When the behavior has no existing scenario:

1. The planner keeps the issue in `Refining`.
2. The test specialist creates one smallest useful scenario and traceability entry.
3. The user reviews that case before the agent creates the next one.
4. Add each approved ID to the issue's `Test cases` section.
5. The issue becomes `Ready` only after the linked scenarios cover its use cases and specification.

Use the risk-based matrix from `docs/WORKFLOW.md` and place each case at the lowest effective test
layer. Equivalent, boundary, negative, state-transition, and flavor cases should not be duplicated
across multiple frameworks unless a layer adds a distinct contract.

Before proposing a UI input case, inspect the target layout's `inputType` and filters, the fragment's
form validators, and any lower-layer domain rules. Record the accepted and blocked values in
`ui-input-contracts.json`. If Android blocks a character, the UI test must assert that rejection or
the unchanged field value. Do not route an impossible blocked value into downstream validation and
guess that it was accepted. Test a bypassed value at the domain or application layer only when that
layer has a real compatibility rule. Automated input uses the IME configured once by
`configure-device` and validated by the Android harness; agents must not depend on stylus,
handwriting, raw coordinates, or a developer-specific keyboard.
Use resource IDs for actions whose visible label can also appear on an IME, and prove the resulting
screen or persisted state rather than asserting text that was already present in the editor.

## Onboarding journeys

`CR-ONB-001` through `CR-ONB-009` are automated for both flavors in
`.maestro/flows/smoke/onboarding-*.yaml`. They cover first-car creation and cancellation, required
and whitespace-only names, negative/positive/blank initial mileage, synchronization setup return,
system Back, and default suspension. The separate `CR-NAV-*` and `CR-UX-*` scenarios are not
part of onboarding.

Run all onboarding journeys on both flavors:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 e2e
```

`@planned` scenarios are known compatibility contracts that do not yet have executable evidence.
Normal pull-request validation permits them and reports the debt. The release command rejects
every planned scenario so a deployment cannot silently omit a known feature:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\validate-feature-catalog.ps1 -Release
```

For every rewrite task:

1. Find the affected scenario IDs before changing production code.
2. Add a missing scenario to the catalog if the behavior is absent.
3. Automate the smallest failing unit or integration test first.
4. Add or update its `traceability.json` entry.
5. Implement the replacement and keep both legacy and new results green until cutover.

Provider live tests are a separate scheduled job. Their Gherkin scenario still needs deterministic
contract automation and becomes release-ready only after the CI workflow and secrets policy are
recorded in `traceability.json`.

Live Dropbox, WebDAV, and Google Drive checks may use provider accounts in an opt-in workflow, but
they must never be the only test. CI must use local/fake provider contracts for deterministic
authentication, upload/download, conflict, failure, and cancellation cases.
