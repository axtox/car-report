---
name: architecture-rfc
description: Guide architecture conversations, reconstruct legacy decisions from code/history, and create linked RFCs and glossary updates for Car Report.
---

# Architecture RFC workflow

## Purpose

Use an RFC when a choice materially affects architecture, persistence, data migration, dependency
direction, synchronization, security, product flavors, cross-feature contracts, or long-term
maintenance. Do not create RFCs for ordinary one-file implementation choices.

## Conversation

1. Restate the decision as one question.
2. List the constraints and quality attributes that matter for this repository.
3. Inspect code and git history before proposing alternatives.
4. Compare at least two realistic options, including "keep current approach" when applicable.
5. Recommend one option and state why; include cost, reversibility, migration, flavor, and risk.
6. Ask the user to approve a new architectural decision.

## RFC format

Use `docs/rfcs/RFC-TEMPLATE.md`. Capture:

- context and problem,
- decision drivers,
- considered options,
- decision outcome,
- consequences and revisit triggers,
- confirmation tests/reviews,
- code/config and commit evidence,
- confidence and inferred-vs-observed evidence,
- related issue IDs and glossary terms.

## Historical reconstruction

For existing behavior:

1. Find the introducing commit and relevant later migrations/refactors.
2. Read the current implementation and tests.
3. Mark facts that code/history prove separately from rationale inferred from them.
4. Use status `Accepted (historical reconstruction)`.
5. Do not claim the original author explicitly chose a rationale unless retained evidence says so.

## Lifecycle

- Allocate the next `RFC-NNN` from `docs/rfcs/index.json`.
- New RFCs start `Proposed`.
- The user approves a new decision before it becomes `Accepted`.
- Rejected and accepted RFCs stay immutable.
- Later changes create a new RFC that supersedes the old one.

## Integration

Add a relative Markdown link to the RFC file in the related issue's `RFCs` section, update
`docs/DOMAIN-GLOSSARY.md` for new or changed domain terms, and run `tools\validate-rfcs.ps1`.
Whenever an RFC is mentioned in either repository artifact, link its `RFC-NNN` text to the relative
Markdown file under `docs/rfcs`.
