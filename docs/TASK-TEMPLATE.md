# Unified feature issue template

Use [the GitHub issue form](../.github/ISSUE_TEMPLATE/car-report-task.yml) for every Car Report
feature, including historical functionality. The final issue contains one feature and no
implementation-plan or harness ceremony.

## Title

```text
CR-<issue-number>: <feature-name>
```

- The feature name is at most 50 characters.
- Prefer a concrete user capability or behavior: `Save first car`, `Restore encrypted backup`.
- Avoid vague names such as `miscellaneous`, `improvement`, `updates`, or `fix issues`.
- GitHub assigns the number; normalize the title immediately after creation.

## Summary

One to three sentences, at most 600 characters. State the user problem, desired outcome, and value.
If the feature introduces or materially uses a domain concept, add one to three compact
`Domain context` bullets:

```markdown
- Car — primary tracking context. Stores name, color and initial mileage; owns refuelings, costs
  and reminders. This scope is required for per-Car reports and behavior.
```

Each domain context bullet is at most 320 characters. Explain:

- what the concept represents,
- what it stores,
- what uses it,
- why it matters or what invariant it protects.

Keep implementation classes and library names out of this section; the canonical definition lives
in [DOMAIN-GLOSSARY.md](DOMAIN-GLOSSARY.md).

## User use cases

One to five bullets, each at most 180 characters:

```markdown
- As a driver, I can <action>, so that <outcome>.
```

Use the product user's language. Include only materially different journeys.

## Specification

Two to eight observable rules, each at most 180 characters. Use `Given / When / Then` when useful:

```markdown
- Given <precondition>, when <action>, then <observable result>.
- Given <invalid or edge input>, when <action>, then <defined error behavior>.
```

The specification must cover the success path and the important negative or boundary behavior needed
to understand the feature.

## Test cases

List existing stable IDs from [qa/features](../qa/features/), for example:

```markdown
- `CR-ONB-001`
- `CR-ONB-002`
```

Do not paste full Gherkin or test code into the issue. If no case exists:

1. Keep the issue in `Refining`.
2. Have the test sub-agent create one scenario at a time.
3. Ask for user review before creating the next case.
4. Add the approved `CR-AREA-NNN` ID to the issue.
5. Mark the issue `Ready` only after the linked cases cover its acceptance behavior.

## Scope

```markdown
- Flavor: `both` | `foss` | `full`
- In: the one feature covered by this issue
- Out: adjacent behavior intentionally excluded
- Constraints: optional data, permission, storage, localization, accessibility, or Android limits
```

Keep each scope/constraint statement concise and at most 300/600 characters.

## Architecture

When the feature introduces or changes an architectural decision, show proposal RFCs and the
accepted ADR separately:

```markdown
- Proposal: [RFC-002](rfcs/RFC-002-proposal.md)
- Proposal: [RFC-003](rfcs/RFC-003-proposal.md)
- Decision: [ADR-002](adrs/ADR-002-decision.md)
```

Create RFCs after the issue's test cases are reviewed. Use one RFC per materially different viable
path; do not manufacture alternatives when only one path is viable. The user chooses, the selected
proposal becomes `Selected`, alternatives become `Rejected`, and an accepted ADR records why.

Always use relative Markdown links. A `Proposed` RFC is not an implementation decision and keeps the
issue in `Refining`. The issue is not ready for code until an accepted ADR link exists. Existing
governing ADRs may be referenced directly without new RFCs. Historical reconstructions are ADRs,
not RFC proposals.

## Author footer

End the body with one plain line, not a heading:

```markdown
Author: [display name](https://github.com/login)
```

- New issues are assigned to `@axtox`.
- Historical records remain unassigned and credit the original GitHub author in the footer when
  that profile is known.
- If a historical author is a repository collaborator, the issue may also be assigned to that
  login; otherwise the Assignees field stays empty.

## Final body

The normalized issue has exactly these product sections:

```markdown
## Summary
...
**Domain context:**
- ...

## User use cases
...

## Specification
...

## Test cases
...

## Architecture
- Proposal: [RFC-___](...)
- Decision: [ADR-___](...)

## Scope
...

Author: [...]
```

Lifecycle, planning status, branch, PR, author lookup, and model routing remain tool metadata rather
than extra prose sections. Historical and active issues use the same body; only state, assignment,
and the author footer differ.
