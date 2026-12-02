Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$workflow = Join-Path $repoRoot "tools\workflow-harness.ps1"
$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) "car-report-workflow-$([Guid]::NewGuid().ToString('N'))"
$testRepo = Join-Path $tempRoot "repo"

function Assert-True {
    param(
        [Parameter(Mandatory = $true)][bool]$Condition,
        [Parameter(Mandatory = $true)][string]$Message
    )
    if (-not $Condition) {
        throw $Message
    }
}

function Assert-Throws {
    param([Parameter(Mandatory = $true)][scriptblock]$Action)
    $threw = $false
    try {
        & $Action
    } catch {
        $threw = $true
    }
    if (-not $threw) {
        throw "Expected operation to fail."
    }
}

try {
    if (-not (Test-Path $workflow)) {
        throw "Workflow harness was not found at $workflow."
    }

    $branch = & $workflow branch-name -TaskId "CR-42" -Title "Add fuel summary and tests" -AsJson |
        ConvertFrom-Json
    Assert-True ($branch.branch -eq "task/CR-42-add-fuel-summary-and-tests") "Unexpected task branch name."
    Assert-Throws {
        & $workflow branch-name -TaskId "GH-42" -Title "Reject the old task prefix"
    }

    $featureGuide = & $workflow guide -Mode "feature-tdd" -Stage "test-first" -AsJson |
        ConvertFrom-Json
    Assert-True ($featureGuide.testExpectation -eq "failed") "Feature TDD mode must start with a failing test."

    $legacyGuide = & $workflow guide -Mode "legacy-characterization" -Stage "test-first" -AsJson |
        ConvertFrom-Json
    Assert-True ($legacyGuide.testExpectation -eq "passed") "Legacy mode must characterize passing behavior."

    $contract = Get-Content -Raw (Join-Path $repoRoot ".github\workflow.json") | ConvertFrom-Json
    Assert-True ([string]$contract.tracking.defaultProvider -eq "github-issues") `
        "GitHub Issues must be the current workflow source of truth."
    Assert-True ([string]$contract.tracking.taskIdFormat -eq "CR-<issue-number>") `
        "Car Report task IDs must use the CR prefix."
    Assert-True ($contract.commits.autoCommit -eq $false) "Workflow must not auto-commit."
    Assert-True ($contract.commits.requiresUserApproval -eq $true) "Every commit must require user approval."
    $issueTemplate = Get-Content -Raw (Join-Path $repoRoot ".github\ISSUE_TEMPLATE\car-report-task.yml")
    Assert-True ($issueTemplate -match "(?m)^  - type: dropdown\r?$" ) "Issue form must define structured task fields."
    Assert-True ($issueTemplate -match "CR-<issue-number>") "Issue form must document CR task IDs."
    $pullRequestTemplate = Get-Content -Raw (Join-Path $repoRoot ".github\PULL_REQUEST_TEMPLATE.md")
    Assert-True ($pullRequestTemplate -match "## Summary:") "PR template must include Summary."
    Assert-True ($pullRequestTemplate -match "## What's new:") "PR template must include What's new."
    Assert-True ($pullRequestTemplate -match "## Task Id and title:") "PR template must include Task Id and title."
    Assert-True (-not ($pullRequestTemplate -match "## Tracking:")) "PR task ID and tracking must be combined."
    Assert-True (-not ($pullRequestTemplate -match "## Verification:")) "CI checks belong in the pipeline, not the PR template."
    Assert-True (-not ($pullRequestTemplate -match "## Compatibility:")) "PR compatibility prose must be removed."
    $workflowYaml = Get-Content -Raw (Join-Path $repoRoot ".github\workflows\android-regression.yml")
    Assert-True ($workflowYaml -match "ready_for_review") "Heavy CI must rerun when a draft PR becomes ready."
    Assert-True (
        [regex]::Matches($workflowYaml, "github\.event\.pull_request\.draft == false").Count -ge 2
    ) "Instrumented and E2E CI must skip draft pull-request commits."
    $architecture = Get-Content -Raw (Join-Path $repoRoot "docs\ARCHITECTURE.md")
    Assert-True ($architecture -match "Onion/Clean Architecture") "Architecture guide must define the dependency rule."
    Assert-True ($architecture -match "SOLID and DDD") "Architecture guide must define SOLID and DDD scope."
    Assert-True ($architecture -match "Ponytail") "Architecture guide must prevent unnecessary abstractions."
    Assert-True (-not (Test-Path (Join-Path $repoRoot ".github\mcp\github-workflow.json"))) `
        "VS Code must reuse its existing GitHub MCP connection, not a tracked repository copy."
    $plannerTools = Get-Content -Raw (Join-Path $repoRoot ".github\agents\android-planner.agent.md")
    $taskTools = Get-Content -Raw (Join-Path $repoRoot ".github\agents\android-task.agent.md")
    Assert-True ($plannerTools -match [regex]::Escape("github/issue_write")) `
        "Planner must use the existing GitHub MCP issue tool."
    Assert-True ($plannerTools -match [regex]::Escape("github/sub_issue_write")) `
        "Planner must use the existing GitHub MCP hierarchy tool."
    Assert-True ($taskTools -match [regex]::Escape("github/create_pull_request")) `
        "Task agent must use the existing GitHub MCP PR tool."
    Assert-True (-not ($taskTools -match [regex]::Escape("github/merge_pull_request"))) `
        "Task agent must not be allowed to auto-merge."

    New-Item -ItemType Directory -Path $testRepo -Force | Out-Null
    & git -C $testRepo init --quiet
    & git -C $testRepo config user.email "workflow-tests@example.invalid"
    & git -C $testRepo config user.name "Workflow Tests"
    & git -C $testRepo config commit.gpgsign false
    & git -C $testRepo config core.autocrlf false
    & git -C $testRepo remote add origin "github:axtox/car-report"
    & git -C $testRepo branch -M master
    Set-Content -Path (Join-Path $testRepo "README.md") -Value "workflow test"
    & git -C $testRepo add README.md
    & git -C $testRepo commit --quiet -m "Initial"
    & git -C $testRepo switch --quiet -c "task/CR-42-add-fuel-summary-and-tests"

    Assert-Throws {
        & $workflow record-test -RepoPath $testRepo -TaskId "CR-42" -Mode "feature-tdd" `
            -TestResult "passed" -Command "gradlew testFossDebugUnitTest" `
            -TestPath "app/src/test/..." -Reason "The first feature test must fail."
    }

    & $workflow record-test -RepoPath $testRepo -TaskId "CR-42" -Mode "feature-tdd" `
        -TestResult "failed" -Command "gradlew testFossDebugUnitTest" `
        -TestPath "app/src/test/..." -Reason "Expected failure: fuel summary is missing."

    $implementation = & $workflow verify -RepoPath $testRepo -TaskId "CR-42" `
        -Mode "feature-tdd" -Stage "implementation" -AsJson | ConvertFrom-Json
    Assert-True ($implementation.valid -eq $true) "Implementation stage should accept recorded TDD evidence."

    Set-Content -Path (Join-Path $testRepo "commit-candidate.txt") -Value "first coherent change"

    foreach ($check in @("focused-test", "unit", "build")) {
        & $workflow record-check -RepoPath $testRepo -TaskId "CR-42" `
            -Mode "feature-tdd" -CheckName $check -CheckResult "passed" `
            -Command "harness $check"
    }

    $headBeforeCommitPlan = (& git -C $testRepo rev-parse HEAD | Out-String).Trim()
    $commitPlan = & $workflow commit-plan -RepoPath $testRepo -TaskId "CR-42" `
        -Mode "feature-tdd" -CommitMessage "Add fuel summary state" -AsJson | ConvertFrom-Json
    Assert-True ($commitPlan.approvalRequired -eq $true) "Commit plan must wait for explicit user approval."
    Assert-True ($commitPlan.committed -eq $false) "Commit planning must not create a commit."
    Assert-True ($commitPlan.message.StartsWith("CR-42: Add fuel summary state")) `
        "Commit plan must include the CR task ID and ready subject."
    Assert-True ($commitPlan.message -match "Co-authored-by: Copilot") `
        "Commit plan must include the required co-author trailer."
    Assert-True ($commitPlan.requiredChecks -contains "focused-test") "Commit plan must require focused tests."
    Assert-True ($commitPlan.requiredChecks -contains "unit") "Commit plan must require unit tests."
    Assert-True ($commitPlan.requiredChecks -contains "build") "Commit plan must require a build."
    Assert-True (-not ($commitPlan.requiredChecks -contains "integration")) `
        "Heavy integration checks must not be required for every commit."
    Assert-True (-not ($commitPlan.requiredChecks -contains "device")) `
        "Heavy device checks must not be required for every commit."
    Assert-True ($commitPlan.files -contains "commit-candidate.txt") `
        "Commit plan must show the files awaiting approval."
    Assert-True (-not ($commitPlan.files | Where-Object { $_ -like "build/reports/workflow/*" })) `
        "Commit plan must never include local workflow evidence."
    $headAfterCommitPlan = (& git -C $testRepo rev-parse HEAD | Out-String).Trim()
    Assert-True ($headBeforeCommitPlan -eq $headAfterCommitPlan) "Commit planning changed HEAD."

    Set-Content -Path (Join-Path $testRepo "commit-candidate.txt") -Value "changed after tests"
    Assert-Throws {
        & $workflow commit-plan -RepoPath $testRepo -TaskId "CR-42" `
            -Mode "feature-tdd" -CommitMessage "Add fuel summary state"
    }
    Set-Content -Path (Join-Path $testRepo "commit-candidate.txt") -Value "first coherent change"

    Assert-Throws {
        & $workflow verify -RepoPath $testRepo -TaskId "CR-42" -Mode "feature-tdd" `
            -Stage "review" -RequiresIntegration -RequiresDevice
    }

    foreach ($check in @("lint", "integration", "device")) {
        & $workflow record-check -RepoPath $testRepo -TaskId "CR-42" `
            -Mode "feature-tdd" -CheckName $check -CheckResult "passed" `
            -Command "harness $check"
    }

    $review = & $workflow verify -RepoPath $testRepo -TaskId "CR-42" `
        -Mode "feature-tdd" -Stage "review" -RequiresIntegration -RequiresDevice -AsJson |
        ConvertFrom-Json
    Assert-True ($review.valid -eq $true) "Review stage should pass after all required checks."

    $prBody = & $workflow pr-body -RepoPath $testRepo -TaskId "CR-42" `
        -Mode "feature-tdd" -Title "Add fuel summary and tests" -IssueNumber 42 `
        -Summary "Add a fuel summary while preserving existing records." `
        -WhatsNew @("Add the fuel-summary state.", "Cover the first missing behavior with a test.") `
        -Stage "review" -RequiresIntegration -RequiresDevice
    $prBodyText = $prBody -join "`n"
    $prBodyLines = @($prBodyText -split "\r?\n")
    Assert-True ($prBodyLines -contains "## Summary:") "PR body is missing Summary heading."
    Assert-True ($prBodyLines -contains "## What's new:") "PR body is missing What's new heading."
    Assert-True ($prBodyLines -contains "## Task Id and title:") "PR body is missing Task Id and title heading."
    Assert-True (-not ($prBodyLines -contains "## Tracking:")) "PR body must combine tracking with the task heading."
    Assert-True (-not ($prBodyLines -contains "## Verification:")) "PR body must not duplicate CI checks."
    Assert-True (-not ($prBodyLines -contains "## Compatibility:")) "PR body must omit compatibility prose."
    Assert-True ($prBodyText -match "Closes #42") "PR body must close the GitHub task."
    Assert-True ($prBodyText -match "feature-tdd: expected failure recorded, then passed") `
        "PR body test note should be concise."

    $prPayload = & $workflow pr-payload -RepoPath $testRepo -TaskId "CR-42" `
        -Mode "feature-tdd" -Title "Add fuel summary and tests" -IssueNumber 42 `
        -Summary "Add a fuel summary while preserving existing records." `
        -WhatsNew @("Add the fuel-summary state.") -RequiresIntegration -RequiresDevice -AsJson |
        ConvertFrom-Json
    Assert-True ($prPayload.title -eq "[CR-42] Add fuel summary and tests") "PR payload title is not task-scoped."
    Assert-True ($prPayload.owner -eq "axtox") "PR payload owner is incorrect."
    Assert-True ($prPayload.repo -eq "car-report") "PR payload repository is incorrect."
    Assert-True ($prPayload.head -eq "task/CR-42-add-fuel-summary-and-tests") "PR payload head branch is incorrect."
    Assert-True ($prPayload.base -eq "master") "PR payload base branch is incorrect."
    Assert-True ($prPayload.body -match "Closes #42") "PR payload body must close the task."

    Assert-Throws {
        & $workflow complete -RepoPath $testRepo -TaskId "CR-42" -Mode "feature-tdd" `
            -PullRequestNumber 77 -PullRequestUrl "https://github.test/pull/77" `
            -PullRequestState "closed" -RequiresIntegration -RequiresDevice
    }

    & $workflow record-check -RepoPath $testRepo -TaskId "CR-42" `
        -Mode "feature-tdd" -CheckName "device" -CheckResult "failed" `
        -Command "harness device"
    Assert-Throws {
        & $workflow complete -RepoPath $testRepo -TaskId "CR-42" -Mode "feature-tdd" `
            -PullRequestNumber 77 -PullRequestUrl "https://github.test/pull/77" `
            -PullRequestState "merged"
    }
    & $workflow record-check -RepoPath $testRepo -TaskId "CR-42" `
        -Mode "feature-tdd" -CheckName "device" -CheckResult "passed" `
        -Command "harness device"

    $completion = & $workflow complete -RepoPath $testRepo -TaskId "CR-42" -Mode "feature-tdd" `
        -PullRequestNumber 77 -PullRequestUrl "https://github.test/pull/77" `
        -PullRequestState "merged" -AsJson | ConvertFrom-Json
    Assert-True ($completion.status -eq "done") "Merged task should be complete."
    Assert-True ($completion.pullRequest.number -eq 77) "Completed task must retain its PR number."

    & git -C $testRepo switch --quiet -c "task/CR-43-capture-legacy-summary"
    Assert-Throws {
        & $workflow record-test -RepoPath $testRepo -TaskId "CR-43" -Mode "legacy-characterization" `
            -TestResult "failed" -Command "gradlew testFossDebugUnitTest" `
            -TestPath "app/src/test/..." -Reason "Legacy characterization cannot expect failure."
    }
    & $workflow record-test -RepoPath $testRepo -TaskId "CR-43" -Mode "legacy-characterization" `
        -TestResult "passed" -Command "gradlew testFossDebugUnitTest" `
        -TestPath "app/src/test/..." -Reason "Current legacy summary result is now characterized."
    $legacyImplementation = & $workflow verify -RepoPath $testRepo -TaskId "CR-43" `
        -Mode "legacy-characterization" -Stage "implementation" -AsJson | ConvertFrom-Json
    Assert-True ($legacyImplementation.valid -eq $true) "Legacy mode should accept passing characterization evidence."

    $newWorktreePath = Join-Path $tempRoot "CR-44-worktree"
    $started = & $workflow start -RepoPath $testRepo -TaskId "CR-44" `
        -Title "Start an isolated worktree" -Mode "feature-tdd" `
        -BaseBranch "master" -WorktreePath $newWorktreePath -AsJson | ConvertFrom-Json
    Assert-True ($started.branch -eq "task/CR-44-start-an-isolated-worktree") `
        "Start action did not create the task-ID branch."
    Assert-True (Test-Path $newWorktreePath) "Start action did not create the task worktree."
    Assert-True (Test-Path $started.evidencePath) "Start action did not initialize task evidence."

    Write-Output "Workflow harness tests passed."
}
finally {
    if (Test-Path $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force
    }
}
