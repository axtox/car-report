# Architecture RFC proposals

An RFC (Request for Comments) is a proposal for one materially different architecture path. It is
not an accepted decision. When a choice has two or more credible paths with different data,
migration, security, flavor, performance, or operational consequences, create one RFC per path and
discuss them after the feature issue and reviewed test cases exist.

## Lifecycle

- `Proposed`: ready for discussion; it cannot drive implementation.
- `Selected`: the user chose this proposal as the basis for the accepted ADR.
- `Rejected`: the user chose a different proposal; retain the reason in the linked ADR.
- `Withdrawn`: the proposal was removed before selection.

RFCs do not become accepted decisions. The selected path is summarized in an immutable ADR under
[`docs/adrs`](../adrs/README.md). If only one viable path exists or an existing ADR already governs
the choice, skip new RFCs and document/confirm the ADR directly.

## Naming

```text
RFC-002-short-proposal-name.md
```

Numbers are consecutive and allocated from [index.json](index.json). Run:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\workflow-harness.ps1 next-rfc-id
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 architecture
```

## Required links

Every RFC links:

- one or more `CR-<issue-number>` items where the decision was introduced or adopted,
- affected glossary terms,
- reviewed test IDs that constrain the proposal,
- code/config evidence and open questions,
- the deciding ADR after the proposal is selected or rejected.

Create RFCs after the issue's test cases are reviewed. A selected or rejected RFC must link the ADR
that recorded the final choice. `RFC-001` was migrated to [ADR-001](../adrs/ADR-001-car-primary-tracking-context.md);
proposal IDs begin at `RFC-002`.

## Template basis

Use [RFC-TEMPLATE.md](RFC-TEMPLATE.md) for the proposal. The accepted ADR template is
[ADR-TEMPLATE.md](../adrs/ADR-TEMPLATE.md).
