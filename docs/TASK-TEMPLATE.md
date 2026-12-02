# Portable Android task template

Use the GitHub issue form at
[.github/ISSUE_TEMPLATE/car-report-task.yml](../.github/ISSUE_TEMPLATE/car-report-task.yml).
The same fields map to Azure DevOps later. The agent should run the
[delivery workflow](WORKFLOW.md), not treat this text as permission to edit production code.

## Work item

- Work item type: idea / epic / feature / task
- Workflow mode: legacy-characterization / feature-tdd
- Tracking ID: `CR-123` (Car Report issue 123)
- Parent epic/feature:
- Board state: Backlog / Refining / Ready / Blocked / In progress / In review / Done
- Session/worktree/branch:
- Pull request ID/URL and merged state:

## Architecture boundary

- Domain rule/value/invariant:
- Application use case and ports:
- Feature/data/platform adapters:
- Reuse or existing legacy behavior:

## Outcome

One sentence describing the user-visible or engineering result.

## Acceptance criteria

- [ ] Observable result 1
- [ ] Observable result 2
- [ ] Required failure/edge case
- [ ] `foss` / `full` scope

## Compatibility

- Data/schema/CSV format:
- Existing behavior that must not change:
- Android versions/devices:
- Offline, permission, accessibility, localization, or sync impact:

## Test-first evidence

- Feature scenario IDs:
- First focused unit/integration test and path:
- Expected first result (`passed` for legacy characterization, `failed` for feature TDD):
- Recorded command and expected failure/pass reason:
- Device journey, if required:
- Existing regression suite affected:

## Agent routing

- Router result:
- Preferred model tier and why:
- Deterministic CLI or script work that must stay outside model context:
- Review or escalation triggers:

## Scope

- In:
- Out:
- Dependencies:
- Child tasks, if this is an epic or feature:

## Definition of done

- [ ] The selected mode recorded its first result correctly; `feature-tdd` fails then passes, while
  `legacy-characterization` passes before replacement.
- [ ] Every commit candidate passed focused tests, unit tests, and a build after its final edit.
- [ ] The user reviewed the exact files and approved each commit/message.
- [ ] Relevant unit, lint, and flavor build checks pass.
- [ ] Instrumented tests pass when Android behavior is involved.
- [ ] Feature catalog and traceability are updated and validated.
- [ ] No secret, generated artifact, or unrelated file changed.
- [ ] MCP-created PR uses `Summary:`, `What's new:`, and `Task Id and title:`.
- [ ] User approved and the merged PR ID/URL is recorded on the task.
- [ ] Final report includes skipped checks and remaining risk.

## Open decisions

List every unresolved option that changes product behavior, user data, security, or supported
devices. Agents must ask about these before implementation; they should not pause for ordinary
internal implementation details.
