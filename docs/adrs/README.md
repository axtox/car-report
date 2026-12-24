# Architecture Decision Records

An ADR records one architecture decision the user accepted for Car Report. The proposal discussion
may live in one or more RFCs, but the ADR is the durable source for the chosen path and its
consequences.

## Lifecycle

- `Accepted`: approved and allowed to guide implementation.
- `Superseded`: replaced by a later ADR; never rewrite the original silently.
- `Accepted (historical reconstruction)`: code/history prove the decision, while its original
  rationale is labeled as reconstructed.

The architecture agent may not accept a new ADR on behalf of the user. After the user chooses a
proposal, it records the choice, why the option won, which RFCs were considered, confirmation tests,
and consequence/revisit triggers.

## Naming

```text
ADR-001-short-decision-name.md
```

Numbers are allocated from [index.json](index.json). Run:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\workflow-harness.ps1 next-adr-id
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 architecture
```

## When RFCs are required

- Create RFC proposal records when at least two materially different viable paths need comparison.
- Use one RFC per path and link every proposal from the issue.
- After the user chooses, mark one RFC `Selected` and the others `Rejected`, then create one
  accepted ADR.
- If only one path is viable or an existing ADR already governs the work, create or reference the
  ADR directly. Do not manufacture RFC ceremony.

## Required links

Every ADR links:

- the deciding feature issue,
- affected glossary terms,
- reviewed test IDs,
- considered RFCs and the selected RFC, or an explicit direct-decision reason,
- code/config evidence and relevant commits,
- confirmation tests and revisit triggers.

Use [ADR-TEMPLATE.md](ADR-TEMPLATE.md). RFC alternatives live under
[`docs/rfcs`](../rfcs/README.md).
