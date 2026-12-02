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
provider-neutral content.

## GitHub MCP in VS Code

Use the existing GitHub MCP server installed in VS Code. Do not add a second repository-local MCP
configuration and do not create a PAT for normal local use.

VS Code's recommended remote server is `https://api.githubcopilot.com/mcp/` with GitHub OAuth. Confirm
it is working in **MCP: List Servers**, then open **Configure tools** and verify these tools are
available:

- `issue_read`, `issue_write`, and `sub_issue_write` for the planner,
- `pull_request_read` and `create_pull_request` for task delivery.

The custom agent profiles allowlist only those GitHub tools. They do not request merge, delete,
repository-administration, Actions, secret, or code-security write tools. If a required tool is
missing, report the MCP setup/permission blocker and stop; do not silently fall back to a browser
or `gh`.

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

## Board and hierarchy

Use the `Car Report work item` issue form for an idea, epic, feature, or task. Keep the hierarchy:

1. Idea: the problem/opportunity.
2. Epic: a large outcome that cannot be one review.
3. Feature: a user capability with a coherent acceptance boundary.
4. Task: one self-contained implementation and pull request.

Use a GitHub Project status with these values:

| Status | Meaning |
| --- | --- |
| `Backlog` | Captured idea or undecomposed work |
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

## 2. Decomposition and Definition of Ready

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

A task is ready only when the issue form contains:

- task ID and parent issue,
- workflow mode,
- outcome and acceptance criteria,
- `foss`/`full` scope,
- data/schema/CSV/backup and Android compatibility scope,
- domain/application responsibility, affected port, and outer adapter boundary,
- the first focused test and expected result,
- Gherkin IDs or an explicit reason the catalog is unaffected,
- dependencies and open decisions,
- model route and review/escalation triggers.

Publish ready tasks through GitHub MCP. If the MCP write operation is unavailable, stop with the
ready issue payload and state the blocker; do not silently switch to a browser or `gh` operation.

## 3. Branch and session isolation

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

## 4. Test-first evidence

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

## 5. Implementation and verification loop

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

## 6. Pull request and user approval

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

## 7. Completion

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
