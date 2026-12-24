---
name: architecture-design
description: Guide idea-stage architecture discussions, compare RFC proposals, record accepted ADRs, and reconstruct legacy decisions for Car Report.
---

# Architecture design workflow

## Purpose

Use this workflow when a choice materially affects architecture, persistence, data migration,
dependency direction, synchronization, security, product flavors, cross-feature contracts, or
long-term maintenance. It is activated after the idea is described, the issue exists, and its test
cases are reviewed.

Create RFCs only when at least two materially different viable options need comparison. Use one RFC
per proposal. If only one path is viable or an existing ADR already governs the choice, skip RFC
ceremony and record/reference the accepted ADR directly.

## Conversation

1. Restate the decision as one question.
2. Confirm the feature issue and reviewed test IDs that constrain the answer.
3. Invite the user's ideas and add repository evidence and alternatives.
4. Inspect code and git history before proposing options.
5. Compare at least two realistic options when RFCs are warranted, including "keep current
   approach" when applicable.
6. Recommend one option with cost, reversibility, migration, flavor, and risk.
7. Ask the user to choose; do not preselect an accepted decision.
8. After the choice, mark one RFC `Selected`, the others `Rejected`, and create an accepted ADR.

## RFC format

Use `docs/rfcs/RFC-TEMPLATE.md` for each proposal:

- context and problem,
- decision drivers,
- one proposed architecture path,
- benefits, costs, compatibility, migration, and risks,
- evaluation plan and open questions,
- code/config and commit evidence,
- related issue IDs, reviewed test IDs, and glossary terms.

Do not record a final decision in an RFC.

## ADR format

Use `docs/adrs/ADR-TEMPLATE.md` after the user decides. Capture the chosen path, why it won,
considered/selected RFCs, consequences, confirmation, revisit triggers, evidence, and confidence.

## Historical reconstruction

For existing behavior:

1. Find the introducing commit and relevant later migrations/refactors.
2. Read the current implementation and tests.
3. Mark facts that code/history prove separately from rationale inferred from them.
4. Record the result directly as `Accepted (historical reconstruction)` in an ADR; do not invent RFCs.
5. Do not claim the original author explicitly chose a rationale unless retained evidence says so.

## Lifecycle

- Allocate proposal `RFC-NNN` IDs from `docs/rfcs/index.json`.
- New RFCs start `Proposed`; selected/rejected RFCs link the deciding ADR.
- Allocate accepted `ADR-NNN` IDs from `docs/adrs/index.json`.
- The user chooses before an ADR becomes `Accepted`.
- Accepted/superseded ADRs stay immutable; later changes create a new superseding ADR.

## Integration

Add relative Markdown links to proposal RFCs and the selected ADR in the issue's `Architecture`
section, update `docs/DOMAIN-GLOSSARY.md` for new or changed domain terms, and run
`tools\android-harness.ps1 architecture`. Link every RFC/ADR ID to its repository-relative file.
