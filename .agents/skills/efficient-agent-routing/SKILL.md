---
name: efficient-agent-routing
description: Use for every Car Report task to select the smallest capable model, bound context and delegation, offload deterministic work to tools, and preserve validation and output quality.
---

# Efficient agent routing

## Route first

Run `tools\route-android-task.ps1` when the task is not already assigned to a model-specific agent.
Use the result as a preferred route, not permission to skip correctness:

- `economy`: docs, one-file fixes, focused fixtures, and deterministic unit tests.
- `balanced`: multi-file feature work and ordinary Kotlin/Compose integration.
- `deep`: RFC proposal/ADR decisions, migrations, user data, CSV/backup, sync/auth, permissions,
  security, or release review.

The user starts with one of two entry agents:

- `car-report-legacy` for `legacy-characterization`.
- `car-report-feature` for idea refinement and `feature-tdd`.

Keep the following specialists internal (`user-invocable: false`) and invoke them through the entry
agent when the matching route is needed:

- `android-task` for bounded general work and orchestration.
- `android-architect` for RFC proposal comparison, accepted ADRs, technology trade-offs, and
  historical decision reconstruction.
- `android-test-engineer` for test creation and characterization.
- `android-modernizer` for multi-file implementation or compatibility work.
- `android-reviewer` for independent high-risk review.

## Spend tokens on uncertainty

1. Read only the repository contract, routing policy, relevant feature IDs, and affected files.
2. Use semantic/LSP lookup, then a targeted symbol or `rg` search. Bound every result.
3. Use scripts, Gradle, Android CLI, Maestro, Git, JSON, and PowerShell for deterministic work.
4. Never ask a model to summarize a log or file that a command can filter, validate, or compare.
5. Keep reusable facts in `docs` or the traceability catalog instead of repeating discovery.
6. Delegate only bounded independent work; provide paths, questions, and the required result shape.
7. Do not ask the parent and a subagent to repeat the same search.

## Context discipline

- At task start, write one outcome, acceptance checks, risk tier, and known affected files.
- Checkpoint instead of expanding an unbounded context.
- Read ranges, not complete large files.
- Return structured facts, IDs, paths, and pass/fail results from helpers.
- Do not paste raw tool output into the model context when a filtered summary or file reference is
  sufficient.

## Quality without waste

Escalate to a stronger route when any of these occur:

- Data loss, schema, CSV, backup, sync, auth, permissions, or intent semantics are involved.
- A bounded attempt fails twice for the same unresolved reason.
- A change affects more than the tier's `maxWorkingFiles`.
- The test or review exposes an unmodeled product behavior.
- The implementation is green but the risk explanation is not confident.

Do not downgrade validation. Every route uses the same unit, flavor, lint, catalog, and device gates
required by the task.

## Output discipline

Keep internal planning terse. User-facing output must remain clear and complete:

- outcome,
- important changes,
- commands and pass/fail,
- skipped checks and risk.

Do not include hidden reasoning, raw logs, repeated file contents, or a narrative of every tool call.
