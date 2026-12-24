# Delivery workflow

## Decision

Use **GitHub Issues as the current task board and source of truth**. Car Report already lives in
GitHub, and GitHub can link a task branch and pull request to an issue and close that issue when the
pull request merges into the default branch. This avoids maintaining a second, machine-local backlog
that can drift from the repository tracker.

The repository keeps the portable field contract in
[car-report-task.yml](../.github/ISSUE_TEMPLATE/car-report-task.yml) and
[workflow.json](../.github/workflow.json). An issue is exported by provider field rather than by
reformatting its acceptance criteria, so it can later move to Azure DevOps with the same outcome,
compatibility, test, dependency, and PR fields.

`CR` stands for Car Report. Task IDs are `CR-<issue-number>`, where the number is the linked GitHub
issue. A future Azure DevOps import can retain this as an external ID without changing the task's
provider-neutral content. Final issue titles always use:

```text
CR-<issue-number>: <issue-name>
```

Because GitHub does not know the issue number until creation, an agent creates the issue with the
portable body, then immediately updates its title to the canonical form. The feature-name part is
at most 50 characters. Prefer a concrete noun/verb outcome and avoid vague words such as `update`,
`improvement`, `miscellaneous`, or `issues`.

## GitHub MCP in VS Code

Use the existing GitHub MCP server installed in VS Code. Do not add a second repository-local MCP
configuration and do not create a PAT for normal local use.

VS Code's recommended remote server is `https://api.githubcopilot.com/mcp/` with GitHub OAuth. Confirm
it is working in **MCP: List Servers**, then open **Configure tools** and verify these tools are
available:

- `issue_read`, `issue_write`, `sub_issue_write`, `get_commit`, `list_commits`,
  `list_repository_collaborators`, and `update_issue_status` for planning and architecture
  reconstruction,
- `pull_request_read` and `create_pull_request` for task delivery.

The custom agent profiles allowlist only those GitHub tools. They do not request merge, delete,
repository-administration, Actions, secret, or code-security write tools. If a required tool is
missing, report the MCP setup/permission blocker and stop; do not silently fall back to a browser
or `gh`.

`android-planner` is the only backlog issue writer. The entry agents and architecture designer
delegate issue changes to it; `android-task` writes only task-delivery state for an existing active
task. For every existing issue, generate `workflow-harness.ps1 issue-payload` and pass its complete
`githubUpdate` object: canonical `title`, `body`, `state`, `state_reason`, and explicit `assignees`.
Keep the title populated even when it did not change. GitHub's
[Update an issue REST endpoint](https://docs.github.com/en/rest/issues/issues#update-an-issue)
allows an omitted title, but the MCP App form is stricter and every returned issue has a title.

When a historical author is not assignable, GitHub requires an empty `assignees` array to clear
existing assignees. Never omit the field, because omission preserves a prior value, and never fall
back to the active-maintainer default. A historical issue can contain only its mapped original
author when that login was verified as a repository collaborator.

An interactive MCP form is one step, not task completion. After the form reports
`Completed Successfully`, call `issue_read` immediately and verify title, body, state, status, and
assignees. Continue the remaining status/hierarchy work after this readback. Do not reopen an
identical form, do not use a prior form card as source data, and do not stop with a blank response.
If the user cancels the form, report that the write was not applied and wait for a new request.
Repository instructions cannot remove an old form card from chat history, but no agent treats it
as current data.

An environment variable named `COPILOT_MCP_GITHUB_PERSONAL_ACCESS_TOKEN` is not needed for the
OAuth-backed VS Code server. A PAT-based variable is useful only for a separately configured MCP
server whose JSON explicitly references that variable, or for Copilot cloud/automation repository
settings. VS Code does not automatically consume arbitrary environment variables. Prefer OAuth and
remove/rotate an unused PAT.

Repository-level MCP settings are a different feature used by Copilot cloud agent, automations, and
code review. Add one only if those cloud workflows must perform GitHub writes; it is not required
for this VS Code workflow and is not loaded automatically from a tracked repository file.

## One-time default-branch protection

Protect the default branch with a ruleset that:

- requires pull requests and disallows direct or force pushes,
- requires the fast regression job and the instrumented flavor checks,
- requires branches to resolve conflicts and become current with the default branch,
- requires an approving review when a second human reviewer is available.

If this remains a single-maintainer repository, the user's explicit approval in the PR/comment plus
green required checks is the approval gate. Keep Maestro non-required until its smoke flow has a
clean, reproducible CI run, then promote it in branch protection.

## Work modes

| Mode | First test result | Production-code rule |
| --- | --- | --- |
| `legacy-characterization` | Must pass against the legacy behavior | Prefer a separate green characterization PR before refactoring or replacing that behavior. |
| `feature-tdd` | Must fail for the expected missing behavior | Do not edit production code until the failing test and expected reason are recorded. |

The `feature-tdd` mode records the failing test before production edits, but a knowingly failing
commit is not required. The first approved commit normally contains the final green test plus the
implementation needed to satisfy it. Every commit on the branch must build and have passing fast
tests.

## Unified Specification-Driven Development body

All current and future issues use the same product specification (SDD):

1. `## Summary` — 1–3 sentences, at most 600 characters.
2. **Domain context inside Summary** — 0–3 terms, at most 320 characters each, explaining what a
   domain concept is, what it stores, what uses it, and why it matters.
3. `## User use cases` — 1–5 persona/need/purpose bullets, at most 180 characters each.
4. `## Specification` — 2–8 observable Given/When/Then rules, at most 180 characters each.
5. `## Test cases` — repository `CR-AREA-NNN` IDs only; no duplicated Gherkin body.
6. Optional `## Architecture` — relative links to RFC proposal alternatives and the accepted
   `ADR-NNN` decision when the feature depends on architecture.
7. `## Scope` — flavor, in, out, and optional concise constraints.
8. One plain `Author: [display name](https://github.com/login)` footer line.

Write as a product owner/business analyst would: lead with value, use the user's vocabulary, state
observable behavior, and omit implementation details that do not constrain the feature. Prefer exact
verbs over broad adjectives. A reviewer should be able to identify the purpose, success path, major
negative path, and test evidence in one screen.

This is the same for historical and active work. Historical records do not gain special
`Historical record` or `Original implementation` sections.

When a feature introduces or changes a domain term, update [DOMAIN-GLOSSARY.md](DOMAIN-GLOSSARY.md)
with the canonical definition and repeat the short user-facing definition in the issue Summary. The
glossary is the durable cross-issue reference; the issue contains the slice needed to implement and
review that feature.

## RFC proposal and ADR process

An RFC is a request for comments on one architecture path. An ADR records the accepted decision.
Use this process only for architecture, technology, persistence, migration, dependency-direction,
synchronization, security, or flavor choices with durable cross-feature consequences.

1. Complete the idea discussion and create the feature issue.
2. Create and review the required `CR-AREA-NNN` cases before selecting architecture.
3. Delegate the constrained architecture question to `android-architect`.
4. If at least two materially different viable paths exist, write one `Proposed` RFC per path.
5. Discuss the RFCs with the user, including their own ideas and the pros/cons, risks, migration,
   flavor, performance, security, reversibility, and confirmation plan.
6. The user chooses. Mark the selected RFC `Selected`, the others `Rejected`.
7. Create one accepted ADR explaining why the selected path won and why the others did not.
8. Link the RFC proposals and ADR in the issue's `## Architecture` section, then update the glossary
   if the decision changes ubiquitous language.
9. Run `tools\android-harness.ps1 architecture`.

If only one path is viable, or an existing ADR already governs the work, do not manufacture RFCs.
Create or reference the ADR directly. For legacy reconstruction, record an
`Accepted (historical reconstruction)` ADR and distinguish evidence from inferred rationale; do not
invent historical RFC proposals.

RFC lifecycle and template: [docs/rfcs/README.md](rfcs/README.md).
ADR lifecycle and template: [docs/adrs/README.md](adrs/README.md).

Keep one feature per issue. Move adjacent capabilities to separate linked issues before the
Definition of Ready rather than creating a long omnibus specification.

## Historical records versus active tasks

| Record type | State | Planning status | Assignee | Purpose |
| --- | --- | --- | --- | --- |
| Historical existing functionality | Closed/completed | `Done` | Original primary implementer only when that GitHub login is a repository collaborator | Preserve behavior that already exists |
| Active delivery task | Open | `Backlog` or `Refining` until tests are linked | `@axtox` | Work that still needs testing, implementation, review, or migration |

A historical record is not a promise to implement anything. It captures the feature for future
agents and links to a child task only when characterization or replacement work begins.

For a historical record:

1. Use Git history to identify the earliest commit that introduced the primary behavior and the
   files that define it.
2. Read that commit through GitHub MCP and use the mapped GitHub author login.
3. Check repository collaborators. GitHub rejects non-collaborator assignees.
4. If the mapped author is assignable, assign them. Otherwise leave Assignees empty and record the
   author's `@login`, introducing commit, and primary files in the issue body. If several people
   materially implemented different parts, use the primary introducing author and record the other
   contributors.
5. If GitHub cannot map the author, leave the issue unassigned and ask one focused question rather
   than guessing.
6. Set planning status to `Done`, close the issue as completed, and do not assign it to the current
   requester or automatically to Copilot.

New active issues are assigned to `@axtox`, the current maintainer. The planner must not copy that
assignment to historical issues. For a historical issue, use author attribution even when the
original author cannot be assigned.

## QA matrix

For every legacy behavior area, propose a risk-based matrix using:

- equivalence classes,
- boundary checks,
- negative cases,
- state transitions,
- both `foss` and `full` where the behavior is shared or may differ.

Place each case at the lowest effective layer. A unit or integration test does not need an identical
Espresso/Maestro copy unless it verifies a distinct UI, Android, or installed-app contract.

For a UI input case, inspect the layout `inputType`/filters, form validators, and lower-layer rules
before naming an input. Record them in [ui-input-contracts.json](../qa/ui-input-contracts.json).
If Android rejects a character, the UI test asserts the rejection or unchanged field value; a
downstream validator test uses a reachable bypass or lower-layer input, not the blocked UI action.
Configure the emulator's input method once with `android-harness.ps1 configure-device` (or through
`bootstrap`). Every later emulator run validates the pinned profile, locale, keyboard IME,
orientation, animations, and clear-state behavior in
[android-test-environment.json](../.github/android-test-environment.json). It must not depend on
stylus, handwriting, raw coordinates, or a developer-specific keyboard. Normal test runs do not
repeat IME discovery or disable commands.

## Board and hierarchy

Use the `Car Report work item` issue form for an idea, epic, feature, or task. Keep the hierarchy:

1. Idea: the problem/opportunity.
2. Epic: a large outcome that cannot be one review.
3. Feature: a user capability with a coherent acceptance boundary.
4. Task: one self-contained implementation and pull request.

Use a GitHub Project status with these values:

| Status | Meaning |
| --- | --- |
| `Backlog` | Captured idea or undecomposed active work |
| `Refining` | Planner is resolving behavior, compatibility, and scope |
| `Ready` | Definition of Ready is complete and a task ID exists |
| `Blocked` | A dependency or unresolved external decision prevents progress |
| `In progress` | One implementation session owns the task |
| `In review` | PR exists and is waiting for user review |
| `Done` | User approved, PR merged, and PR ID/URL is stored on the task |

Create one Project named `Car Report Delivery` with those status values and add every work item
created from the issue form. This one-time Project setup is provider state, not repository code; the
issue form and portable fields remain usable if that setup has not happened yet.

GitHub remains authoritative for board status. The ignored
`build\reports\workflow\<task-id>.json` file is only branch-local TDD and verification evidence; it
is not a second board.

## 1. Idea and interactive refinement

Start `Car Report Feature` for a new idea. Its internal `android-planner` sub-agent may create
multiple ideas and backlog items in one planning session. Start `Car Report Legacy` when the goal is
to preserve and test behavior that already exists. The entry agent asks one focused question when a
choice affects user-visible behavior, data, security, sync, permissions, Android compatibility, or
supported flavors.

For an idea to become an epic or feature, record:

- problem and non-goals,
- observable outcome,
- users or system capabilities affected,
- flavor/data/platform/security compatibility,
- unresolved decisions and dependencies.

## 2. Feature issue and decomposition

Split a feature into the smallest set of tasks that are still complete and reviewable. One task
should:

- address one observable outcome,
- produce one pull request,
- include its related test code,
- leave the application buildable,
- have finite acceptance criteria and no blocking product decision,
- touch a bounded set of callers/resources rather than arbitrarily many files.

Do not split an API from its only usage, a UI from its behavior, or a test into a useless fragment.
Do not combine unrelated cleanup with a feature. Google engineering guidance calls this a
[small, self-contained change](https://google.github.io/eng-practices/review/developer/small-cls.html).

Publish the initial feature/task issue through GitHub MCP with:

- the canonical `CR-<number>: <name>` title,
- one feature with a concise summary, user use cases, and observable specification,
- the domain context for any newly introduced or materially used concept,
- `foss`/`full` scope,
- an architecture-decision flag when the feature may need a durable choice,
- optional constraints, dependencies, and open decisions,
- the final Author footer line.

The issue remains `Refining` until tests and any required architecture are resolved. If the MCP
write operation is unavailable, stop with the issue payload and state the blocker.

## 3. Test discovery and review

The issue links to stable IDs in `qa/features` and `qa/traceability.json`. Do not copy the full
scenario into the issue. The agent:

1. Searches the catalog for existing scenario IDs matching the use cases/specification.
2. Adds only the smallest relevant IDs to `## Test cases`.
3. If a required behavior has no scenario, keeps the issue in `Refining`.
4. Delegates one missing scenario to the hidden test specialist, asks for user review, and waits.
5. Creates the next scenario only after the prior scenario is approved.
6. Advances to architecture only after all required cases are reviewed and linked.

This preserves SDD without turning the issue into a duplicate test document.

## 4. Architecture proposals and decision

After the tests are reviewed:

1. Decide whether the feature actually needs a new architecture decision.
2. If multiple viable paths have material trade-offs, create one RFC for each path.
3. Discuss the RFCs and the user's own ideas; recommend but do not choose for the user.
4. Record the selection in an accepted ADR, marking RFCs selected/rejected.
5. If only one path is viable or an existing ADR governs it, record/reference the ADR directly.
6. Keep the issue in `Refining` until the accepted ADR link exists.

No production code starts from a `Proposed` RFC.

## 5. Definition of Ready and branch isolation

A task becomes `Ready` only when it has reviewed tests and, when architecture is required, an
accepted ADR. Proposal RFCs are comparison context and do not replace the ADR.

Use one session and one worktree per implementation task:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\workflow-harness.ps1 start `
  -TaskId CR-123 `
  -Title "Add fuel summary and tests" `
  -Mode feature-tdd
```

The command creates:

```text
task/CR-123-add-fuel-summary-and-tests
```

and a sibling worktree based on the repository default branch. Open the resulting worktree in a
dedicated Copilot session. The planning session remains free to refine the board and prepare the
next independent task.

This is preferable to a mode switch inside one implementation session:

- uncommitted code cannot contaminate the next task,
- the review context stays attached to its branch,
- a PR awaiting review does not block independent work,
- the task's test-first evidence stays next to its branch.

Start another task while one is in review only when there is no true dependency. A dependent task
waits for the predecessor to merge. Stacked PRs are an explicit exception and must say which PR is
the base and in which order the stack must merge.

Never change production code on the default branch or on a branch belonging to another task. Return
review fixes to the original task session/worktree. The mode and tracking ID are immutable after
`start`; if the task's fundamental outcome changes, close or refine it and create the appropriate
follow-up task instead of repurposing the branch.

## 6. Test-first evidence

In a `feature-tdd` task, run the smallest acceptance test and record the expected failure:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\workflow-harness.ps1 record-test `
  -TaskId CR-123 `
  -Mode feature-tdd `
  -TestResult failed `
  -Command "powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 unit" `
  -TestPath "app\src\test\..." `
  -Reason "Expected failure: the new fuel-summary behavior is missing."
```

In a `legacy-characterization` task, the test result must be `passed` and must record the existing
behavior without production changes:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\workflow-harness.ps1 record-test `
  -TaskId CR-124 `
  -Mode legacy-characterization `
  -TestResult passed `
  -Command "powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 unit" `
  -TestPath "app\src\test\..." `
  -Reason "Characterizes the current fuel balancing result."
```

The harness rejects the wrong result and rejects any later verification that lacks the test-first
record.

## 7. Implementation and verification loop

After test-first evidence, work in coherent commit-sized increments. An increment can contain a
behavior, its focused test, and its directly affected wiring; it should not mix unrelated cleanup.

For each proposed commit:

1. Implement the smallest coherent increment.
2. Run the focused test, the relevant fast unit suite, and the build.
3. Record the three passing checks.
4. Run `commit-plan` to produce the exact file list, diff fingerprint, and ready commit message.
5. Present the candidate and let the user review the code. Do not stage unrelated files.
6. Wait for explicit approval, stage only the approved files, and create the approved commit.

The agent never commits on its own. `commit-plan` is read-only and changes neither Git index nor
HEAD. Its required fast gates are `focused-test`, `unit`, and `build`; a later edit invalidates the
candidate because each check stores the tested working-tree fingerprint. Approval applies to that
exact fingerprint, file list, and message; any edit requires a new test run, plan, and approval.

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\workflow-harness.ps1 record-check `
  -TaskId CR-123 `
  -Mode feature-tdd `
  -CheckName focused-test -CheckResult passed `
  -Command "gradlew.bat --no-daemon testFossDebugUnitTest --tests ..."

powershell -ExecutionPolicy Bypass -File .\tools\workflow-harness.ps1 record-check `
  -TaskId CR-123 `
  -Mode feature-tdd `
  -CheckName unit -CheckResult passed `
  -Command "powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 unit"

powershell -ExecutionPolicy Bypass -File .\tools\workflow-harness.ps1 record-check `
  -TaskId CR-123 `
  -Mode feature-tdd `
  -CheckName build -CheckResult passed `
  -Command "powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 build"

powershell -ExecutionPolicy Bypass -File .\tools\workflow-harness.ps1 commit-plan `
  -TaskId CR-123 `
  -Mode feature-tdd `
  -CommitMessage "Add fuel summary state" `
  -AsJson
```

Use several focused commits when they make the branch easier to review, not one commit per trivial
line. A ready task branch may contain multiple coherent commits. The configured squash merge keeps
the final default-branch history small, while the intermediate PR history explains the work.

When the task is ready for review, rerun the final fast gates on the current committed tree, then
record lint plus the applicable heavier checks:

- `integration` for database, adapter, fake-provider, backup, CSV, or cross-layer contracts,
- `device` for Android-framework or instrumented behavior,
- `e2e` for a high-value installed-app journey,
- `catalog` when Gherkin/traceability changes.

Do not run all heavy checks on each commit. Run them before the PR leaves draft/enters review and
before final merge. Gate the final state with:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\workflow-harness.ps1 verify `
  -TaskId CR-123 `
  -Mode feature-tdd `
  -Stage review `
  -RequiresIntegration `
  -RequiresDevice `
  -RequiresE2E `
  -RequiresCatalog
```

A failed required check sends the task back to implementation. An infrastructure retry does not
turn a failed assertion into a pass. Once `device`, `e2e`, or `catalog` is declared at review, the
workflow persists that requirement and blocks later completion even if the flag is omitted.
`integration` follows the same persistence rule.

## 8. Pull request and user approval

Generate the complete MCP PR payload from recorded evidence:

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\workflow-harness.ps1 pr-payload `
  -TaskId CR-123 `
  -Mode feature-tdd `
  -Title "Add fuel summary and tests" `
  -IssueNumber 123 `
  -Summary "Preserve fuel records while adding the new summary." `
  -WhatsNew @("Add the summary state.", "Cover the behavior with focused tests.") `
  -RequiresIntegration `
  -RequiresDevice `
  -RequiresE2E `
  -AsJson
```

Pass the returned `owner`, `repo`, `title`, `head`, `base`, and `body` directly to GitHub MCP to
create the PR. The payload produces:

- head: `task/CR-123-add-fuel-summary-and-tests`,
- base: the default branch,
- title: `[CR-123] Add fuel summary and tests`,
- body: the generated `.github/PULL_REQUEST_TEMPLATE.md` sections,
- closing link: `Closes #123`.

The agent must never merge its own PR. It waits for the user to review and approve. The user may keep
it in draft while making approved commit candidates. The fast CI job runs during that period;
integration and device jobs wait until the PR is marked ready for review. Final review requires all
applicable heavy checks.

## 9. Completion

After the user merges:

1. Read the pull request through GitHub MCP and confirm it is `merged`.
2. Store the PR number and URL on the issue; the linked issue closes when `Closes #123` merges to
   the default branch.
3. Move the Project item to `Done`.
4. Record the completion locally for the task session.

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\workflow-harness.ps1 complete `
  -TaskId CR-123 `
  -Mode feature-tdd `
  -PullRequestNumber 456 `
  -PullRequestUrl "https://github.com/axtox/car-report/pull/456" `
  -PullRequestState merged `
  -RequiresDevice
```

Do not mark a task complete while CI is failing, the PR is open, the user has not approved/merged,
or the task lacks a migrated/rollback path.

## Future Azure DevOps migration

Map the issue form fields directly:

| Portable field | GitHub | Azure DevOps |
| --- | --- | --- |
| Work item kind | Issue type / title | Epic, Feature, User Story, Task |
| Hierarchy | Sub-issues / parent | Parent-child links |
| Outcome and acceptance criteria | Issue form/body | Description and Acceptance Criteria |
| State | Project status | System.State / board column |
| Task ID | `CR-<number>` | Azure work item ID plus original Car Report issue ID |
| Dependencies | Issue dependency/link | Related/Predecessor link |
| Branch | Branch development link | Build/commit link |
| Pull request | Linked PR / closing keyword | PR work-item link |
| TestOps identity | `@CR-*` scenario IDs | Test Case automation IDs |

Keep the portable fields stable even if the provider-specific labels or IDs change.

## Best-practice basis

GitHub recommends isolated branches, draft pull requests, frequent base updates, and protected
branches in [Writing code for a project](https://docs.github.com/en/pull-requests/concepts/writing-code-for-a-project).
It also supports linking a PR to an issue with `Closes #...` and automatically closing that issue on
merge in [Linking a pull request to an issue](https://docs.github.com/en/issues/tracking-your-work-with-issues/using-issues/linking-a-pull-request-to-an-issue).
Google recommends small, self-contained PRs with their tests while allowing the next PR to start
during review.
