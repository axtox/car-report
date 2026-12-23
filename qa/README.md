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
