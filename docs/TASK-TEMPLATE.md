# Android task template

Copy this contract into an issue or Azure DevOps work item. It is intentionally board-agnostic.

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
- First focused unit/integration test:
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

## Definition of done

- [ ] Focused tests fail before and pass after the change.
- [ ] Relevant unit, lint, and flavor build checks pass.
- [ ] Instrumented tests pass when Android behavior is involved.
- [ ] Feature catalog and traceability are updated and validated.
- [ ] No secret, generated artifact, or unrelated file changed.
- [ ] Final report includes skipped checks and remaining risk.

## Open decisions

List every unresolved option that changes product behavior, user data, security, or supported
devices. Agents must ask about these before implementation; they should not pause for ordinary
internal implementation details.
