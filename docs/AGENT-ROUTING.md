# Agent and model routing

The harness prefers the smallest Copilot Pro model that can complete the task safely. It does not
trade away tests or review quality: cheaper routes get narrower scope, and higher-risk work
escalates.

## Preferred model tiers

The machine-readable source is [.github/agent-routing.json](../.github/agent-routing.json).
Models are preferences, not secret or vendor requirements. This policy was verified against the
December 2026 Copilot Pro matrix and is rechecked when pricing or plan availability changes.

| Tier | Preferred model | Copilot Pro / VS Code | Default price per 1M input/output tokens | Use |
| --- | --- | --- | --- | --- |
| Economy | `mai-code-2-flash` | Available | `$0.05 / $0.25` through 2027-05-17 | Focused tests, docs, fixtures, bounded fixes |
| Balanced | `gpt-6-luna` | Available | `$0.10 / $0.50` | Idea refinement, Kotlin/Compose features, multi-file implementation, complex test design |
| Deep | `mai-code-2` | Available | `$0.50 / $2.50` through 2027-05-17 | Architecture RFC/ADR, data, migration, security, sync, release decisions |

GitHub's December 2026
[plan matrix](https://docs.github.com/en/copilot/reference/ai-models/supported-models) lists all
three models for Copilot Pro and its
[client matrix](https://docs.github.com/en/copilot/reference/ai-models/supported-models) lists them
for VS Code. `gpt-5.4-mini` is not in that current matrix. Prices are from GitHub's
[models and pricing reference](https://docs.github.com/en/copilot/reference/copilot-billing/models-and-pricing);
they are usage costs, not guaranteed cost per task.

## Why these three models

- **Economy: MAI Code 2 Flash.** Microsoft's max-effort Copilot-CLI runs averaged 61.0% across
  DeepSWE 1.1, Terminal-Bench 2.1, and SWE-Atlas at an estimated `$0.052` per task. GPT-6 Luna
  averaged 55.1% at `$0.080`, and Claude Haiku 5.5 averaged 53.9% at about `$0.319`. These are
  vendor-configured benchmark comparisons, not universal rankings, but they match the economy
  profile's narrow-edit and test workload. MAI's
  [published evaluation](https://microsoft.ai/news/introducing-mai-code-2-and-mai-code-2-flash/)
  also identifies targeted edits, explanations, routine fixes, and rapid iterations as Flash's
  intended use. A
  [benchmark reconstruction](https://agentspulse.github.io/tutorials/mai-code-2-flash/) documents
  the 61.0%, 55.1%, and 53.9% averages and the stated per-task costs.
- **Balanced: GPT-6 Luna.** GPT-6 Luna is the available successor to GPT-5.6 Luna for this workload.
  [OpenAI's launch results](https://openai.com/index/introducing-gpt-6-sol-and-luna/) report half
  the token price, a 5.4-point AutomationBench gain at 58% lower task cost, and 66.6% on DeepSWE at
  max effort. It is also materially cheaper than the deep tier for ordinary multi-file work.
- **Deep: MAI Code 2.** Microsoft's max-effort, four-benchmark average reports 98% of GPT-6.1 Sol's
  performance at 40% of the cost and 96% of Claude Opus 5.5's performance at 5% of the cost. GitHub
  describes MAI Code 2 as a deep-reasoning and complex-coding model. Keep the mandatory independent
  reviewer gate; a good benchmark does not replace migration and data-loss tests.

Claude Haiku 5.5 is available and can be stronger on some coding rankings. An independent
December 2026 aggregate reports a 68.5 coding index versus 54.9 for GPT-6 Luna, and higher LiveBench
coding accuracy (77.6% versus 70.8%). It also reports LiveBench task cost of `$1.1696` versus
`$0.1356`, so the added score does not make it a cheaper agent default. Its `$0.10 / $0.50` rate
rises to `$0.50 / $2.50` above 100K input tokens. See the aggregate's
[Haiku 5.5](https://llmbenchmark.ai/models/claude-haiku-5-5) and
[GPT-6 Luna](https://llmbenchmark.ai/models/gpt-6-luna) model pages. Use Haiku as an explicit
override for a demonstrated quality problem, not as the general default.

The MAI promotional rates end on May 17, 2027. At that point Flash's list price becomes
`$0.10 / $0.50` and MAI Code 2 becomes `$1.00 / $5.00`; re-run the benchmark and plan-availability
review before keeping that default. All benchmark claims are workload-specific, and no model can
substitute for the harness's unit, flavor, lint, catalog, device, and review gates.

The router estimates work, not a final answer:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\route-android-task.ps1 `
  -Task "Migrate Room v11 while preserving every historical upgrade"
```

The coordinator checks the result and delegates to that profile. The route is overridden upward
when the task's actual callers, data contract, flavor scope, or test gap increases its risk.
The returned model comes from the selected tier. For high-risk implementation, the coordinator
overrides the implementation profile's balanced default with `mai-code-2` and requires an
independent reviewer gate.

## User-facing agents

The user selects one of two entry agents:

| Entry agent | Mode | Use |
| --- | --- | --- |
| `Car Report Legacy` | `legacy-characterization` | Document and automate current behavior before a rewrite/refactor |
| `Car Report Feature` | `feature-tdd` | Refine an idea, decompose backlog work, and deliver a new feature test-first |

The seven specialist profiles (`android-planner`, `android-task`, `android-test-engineer`,
`android-test-architect`, `android-architect`, `android-modernizer`, and `android-reviewer`) are
internal sub-agents.
They are marked `user-invocable: false`, so they do not clutter the agent picker. Entry agents invoke
them programmatically based on the router and risk tier.

## Routing rules

1. The user chooses `Car Report Legacy` or `Car Report Feature`; that entry agent owns the session
   and routes internally.
2. Route idea discovery, epic/feature refinement, task decomposition, and Definition of Ready to
   `android-planner`. It creates tracking work but does not implement production behavior.
3. Route RFC proposal comparison, technology choices, cross-feature architecture, accepted ADRs,
   and historical decision reconstruction to `android-architect`. It may recommend but cannot
   choose a new decision without user approval.
4. Use an economy model for mechanical work with clear acceptance criteria and at most three
   affected files.
5. Use a test specialist for characterization, Gherkin, fixtures, and emulator journeys. Use the
   `android-test-architect` profile only when P0 data, migration, sync, security, or release
   semantics are involved.
6. Use a balanced implementation model for multi-file feature/UI work with known tests.
7. Use a deep model only for architecture RFC/ADR, database, CSV, backup, sync/auth, permissions, security, or release
   review, or after a bounded route fails twice.
8. Never delegate the same search to parent and child.
9. Never create a broad agent when one local command or targeted search answers the question.
10. Route routine work through CLI/scripts before context is sent to another model.

## Token and context controls

| Technique | Required practice |
| --- | --- |
| Search | Use LSP/semantic lookup first, then targeted `rg` with path/glob and a result limit |
| Files | Read narrow ranges; do not dump large files, reports, or logs |
| Logs | Filter to summary/failure markers; keep full output in build artifacts |
| Research | Use a bounded research subagent only for independent current-information work |
| Inventory | Store stable findings in docs, feature IDs, and traceability instead of rediscovering |
| Delegation | Pass only objective, affected paths, constraints, and expected result schema |
| Output | Report outcome, commands, checks, and risk; omit raw tool chronology |
| Reasoning | Keep internal notes terse; user feedback stays complete and readable |
| Validation | Identical quality gates for all model tiers |

The router also returns a reply-budget target (6, 8, or 10 bullets). Treat it as an economy limit for
routine progress reporting, not a reason to omit a failed check or unresolved risk.

## Local and deterministic work

Prefer these tools before model-based rewriting:

- `route-android-task.ps1` for route selection.
- `validate-feature-catalog.ps1` for Gherkin/traceability checks.
- Android CLI, `adb`, and Maestro for device setup and journeys.
- Gradle wrapper tasks for compile, test, and lint.
- Git diff/search tools for change inventory and symbol verification.
- PowerShell scripts for mechanical file, checksum, and report processing.

## Escalation and quality floor

Model savings never justify:

- skipping a characterization test,
- guessing a migration or public behavior,
- hiding a failed check,
- omitting either product flavor,
- weakening security or permission validation,
- or deleting legacy code before replacement evidence is green.

If a smaller route cannot satisfy those conditions, checkpoint the known facts and move upward.
