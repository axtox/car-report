[CmdletBinding()]
param(
    [Parameter(Position = 0, Mandatory = $true)]
    [ValidateSet("guide", "branch-name", "start", "record-test", "record-check", "commit-plan", "verify", "pr-body", "pr-payload", "complete")]
    [string]$Action,

    [ValidateSet("legacy-characterization", "feature-tdd")]
    [string]$Mode = "feature-tdd",

    [ValidateSet("idea", "decomposition", "ready", "test-first", "implementation", "verification", "review", "done")]
    [string]$Stage = "idea",

    [string]$TaskId,
    [string]$Title,
    [string]$RepoPath,
    [string]$GitHubOwner,
    [string]$GitHubRepo,
    [string]$EvidencePath,
    [string]$BaseBranch,
    [string]$WorktreePath,
    [ValidateSet("failed", "passed")]
    [string]$TestResult,
    [string]$TestPath,
    [string]$Reason,
    [string]$CheckName,
    [ValidateSet("failed", "passed")]
    [string]$CheckResult,
    [string]$Command,
    [string]$CommitMessage,
    [int]$IssueNumber,
    [string]$Summary,
    [string[]]$WhatsNew = @(),
    [string]$Risk = "No known risk. No checks were skipped.",
    [int]$PullRequestNumber,
    [string]$PullRequestUrl,
    [ValidateSet("open", "closed", "merged")]
    [string]$PullRequestState,
    [switch]$RequiresDevice,
    [switch]$RequiresIntegration,
    [switch]$RequiresE2E,
    [switch]$RequiresCatalog,
    [switch]$AsJson
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$contractPath = Join-Path (Join-Path $repoRoot ".github") "workflow.json"
$contract = Get-Content -Raw $contractPath | ConvertFrom-Json

function Get-RepositoryPath {
    if ($RepoPath) {
        return (Resolve-Path $RepoPath).Path
    }
    return $repoRoot
}

function Get-NormalizedTaskId {
    param([Parameter(Mandatory = $true)][string]$Value)
    $normalized = $Value.Trim().ToUpperInvariant()
    if ($normalized -notmatch "^CR-\d+$") {
        throw "Task ID '$Value' must use Car Report format, for example CR-123."
    }
    return $normalized
}

function Get-BranchSlug {
    param([Parameter(Mandatory = $true)][string]$Value)
    $slug = $Value.Trim().ToLowerInvariant()
    $slug = $slug -replace "[^a-z0-9]+", "-"
    $slug = $slug.Trim("-")
    if (-not $slug) {
        $slug = "task"
    }
    $maxLength = [int]$contract.branch.maxSlugLength
    if ($slug.Length -gt $maxLength) {
        $slug = $slug.Substring(0, $maxLength).TrimEnd("-")
    }
    return $slug
}

function Get-TaskBranch {
    param(
        [Parameter(Mandatory = $true)][string]$Value,
        [Parameter(Mandatory = $true)][string]$TaskTitle
    )
    $id = Get-NormalizedTaskId $Value
    $slug = Get-BranchSlug $TaskTitle
    return [pscustomobject][ordered]@{
        taskId = $id
        slug = $slug
        branch = "$($contract.branch.prefix)/$id-$slug"
    }
}

function Invoke-Git {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string[]]$Arguments
    )
    $output = & git -C $Root @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "git $($Arguments -join ' ') failed in $Root."
    }
    return $output
}

function Get-CurrentBranch {
    param([Parameter(Mandatory = $true)][string]$Root)
    return ((Invoke-Git -Root $Root -Arguments @("branch", "--show-current")) | Out-String).Trim()
}

function Assert-TaskBranch {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string]$Value
    )
    $id = Get-NormalizedTaskId $Value
    $currentBranch = Get-CurrentBranch -Root $Root
    if ($currentBranch -notlike "$($contract.branch.prefix)/$id-*") {
        throw "Task $id must be changed on a '$($contract.branch.prefix)/$id-<short-title>' branch; current branch is '$currentBranch'."
    }
    return $currentBranch
}

function Get-EvidenceFile {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string]$Value
    )
    if ($EvidencePath) {
        return $EvidencePath
    }
    $id = Get-NormalizedTaskId $Value
    return Join-Path $Root "build\reports\workflow\$id.json"
}

function New-Evidence {
    param(
        [Parameter(Mandatory = $true)][string]$Value,
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string]$WorkflowMode
    )
    return [pscustomobject][ordered]@{
        schemaVersion = 1
        taskId = Get-NormalizedTaskId $Value
        title = $Title
        mode = $WorkflowMode
        branch = Get-CurrentBranch -Root $Root
        baseBranch = $BaseBranch
        status = "active"
        testFirst = $null
        checks = @()
        requiredChecks = @(Get-RequiredChecks)
        pullRequest = $null
        completedAt = $null
    }
}

function Get-Evidence {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string]$Value,
        [Parameter(Mandatory = $true)][string]$WorkflowMode
    )
    $path = Get-EvidenceFile -Root $Root -Value $Value
    if (-not (Test-Path $path)) {
        return New-Evidence -Value $Value -Root $Root -WorkflowMode $WorkflowMode
    }
    $evidence = Get-Content -Raw $path | ConvertFrom-Json
    if ([string]$evidence.mode -ne $WorkflowMode) {
        throw "Task evidence mode is '$($evidence.mode)', but '$WorkflowMode' was requested."
    }
    if ([string]$evidence.taskId -ne (Get-NormalizedTaskId $Value)) {
        throw "Task evidence belongs to '$($evidence.taskId)', not '$Value'."
    }
    if (-not ($evidence.PSObject.Properties.Name -contains "requiredChecks")) {
        $evidence | Add-Member -MemberType NoteProperty -Name "requiredChecks" `
            -Value @([string[]]$contract.requiredChecks)
    }
    return $evidence
}

function Save-Evidence {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string]$Value,
        [Parameter(Mandatory = $true)][object]$Evidence
    )
    $path = Get-EvidenceFile -Root $Root -Value $Value
    $directory = Split-Path $path -Parent
    New-Item -ItemType Directory -Path $directory -Force | Out-Null
    $Evidence | ConvertTo-Json -Depth 10 | Set-Content -Path $path -Encoding UTF8
    return $path
}

function Get-Sha256Hex {
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [byte[]]$Bytes
    )
    $algorithm = [System.Security.Cryptography.SHA256]::Create()
    try {
        $hash = $algorithm.ComputeHash($Bytes)
        return ($hash | ForEach-Object { $_.ToString("x2") }) -join ""
    }
    finally {
        $algorithm.Dispose()
    }
}

function Get-WorkingTreeFingerprint {
    param([Parameter(Mandatory = $true)][string]$Root)
    $builder = [System.Text.StringBuilder]::new()
    $diff = & git -C $Root diff --binary --no-ext-diff HEAD --
    [void]$builder.Append($diff -join "`n")

    $untrackedFiles = @(& git -C $Root ls-files --others --exclude-standard | Sort-Object)
    foreach ($relativePath in $untrackedFiles) {
        if ($relativePath -replace "\\", "/" -like "build/reports/workflow/*") {
            continue
        }
        [void]$builder.Append("`nfile:")
        [void]$builder.Append($relativePath)
        $fullPath = Join-Path $Root $relativePath
        if (Test-Path -LiteralPath $fullPath -PathType Leaf) {
            $content = [System.IO.File]::ReadAllBytes($fullPath)
            [void]$builder.Append(":")
            [void]$builder.Append((Get-Sha256Hex -Bytes $content))
        }
    }

    $utf8 = [System.Text.Encoding]::UTF8.GetBytes($builder.ToString())
    return Get-Sha256Hex -Bytes $utf8
}

function Get-ChangedFiles {
    param([Parameter(Mandatory = $true)][string]$Root)
    $status = @(& git -C $Root status --short --untracked-files=all)
    $files = @($status | ForEach-Object {
        $path = $_.Substring(3)
        if ($path -match " -> ") {
            $path = ($path -split " -> " | Select-Object -Last 1)
        }
        $path.Trim().Trim('"')
    } | Where-Object { $_ } | Select-Object -Unique)
    return @($files | Where-Object {
        ($_ -replace "\\", "/") -notlike "build/reports/workflow/*"
    })
}

function Get-DefaultBranch {
    param([Parameter(Mandatory = $true)][string]$Root)
    if ($BaseBranch) {
        return $BaseBranch
    }
    & git -C $Root show-ref --verify --quiet "refs/remotes/origin/HEAD" 2>$null
    if ($LASTEXITCODE -eq 0) {
        $remoteHead = & git -C $Root symbolic-ref --short "refs/remotes/origin/HEAD" 2>$null
        if ($LASTEXITCODE -eq 0 -and $remoteHead) {
            return ($remoteHead | Out-String).Trim()
        }
    }
    foreach ($candidate in @("main", "master", "origin/main", "origin/master")) {
        & git -C $Root show-ref --verify --quiet "refs/heads/$candidate" 2>$null
        if ($LASTEXITCODE -eq 0) {
            return $candidate
        }
        & git -C $Root show-ref --verify --quiet "refs/remotes/$candidate" 2>$null
        if ($LASTEXITCODE -eq 0) {
            return $candidate
        }
    }
    throw "Unable to determine the base branch. Pass -BaseBranch explicitly."
}

function Get-GitHubRepository {
    param([Parameter(Mandatory = $true)][string]$Root)
    if ($GitHubOwner -xor $GitHubRepo) {
        throw "Pass both -GitHubOwner and -GitHubRepo, or omit both to derive them from the Git remote."
    }
    if ($GitHubOwner -and $GitHubRepo) {
        return [pscustomobject][ordered]@{
            owner = $GitHubOwner
            repo = $GitHubRepo
        }
    }

    $remoteNames = @(& git -C $Root remote)
    $orderedRemoteNames = @(
        @($remoteNames | Where-Object { $_ -eq "origin" })
        @($remoteNames | Where-Object { $_ -eq "github" })
        @($remoteNames | Where-Object { $_ -notin @("origin", "github") })
    )
    foreach ($remoteName in $orderedRemoteNames) {
        $url = (& git -C $Root config --get "remote.$remoteName.url" 2>$null | Out-String).Trim()
        if ($url -match "^(?:(?:https?://)?github\.com[:/]|git@github\.com:|ssh://git@github\.com/|github:)(?<owner>[^/]+)/(?<repository>[^/]+?)(?:\.git)?$") {
            return [pscustomobject][ordered]@{
                owner = $Matches.owner
                repo = $Matches.repository
            }
        }
    }
    throw "Unable to derive the GitHub owner and repository from Git remotes. Pass -GitHubOwner and -GitHubRepo."
}

function Get-RequiredChecks {
    $checks = @([string[]]$contract.requiredChecks)
    if ($RequiresDevice) {
        $checks += "device"
    }
    if ($RequiresE2E) {
        $checks += "e2e"
    }
    if ($RequiresIntegration) {
        $checks += "integration"
    }
    if ($RequiresCatalog) {
        $checks += "catalog"
    }
    return @($checks | Select-Object -Unique)
}

function Test-Verification {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string]$Value,
        [Parameter(Mandatory = $true)][string]$WorkflowMode,
        [Parameter(Mandatory = $true)][string]$WorkflowStage
    )
    $branch = Assert-TaskBranch -Root $Root -Value $Value
    $evidence = Get-Evidence -Root $Root -Value $Value -WorkflowMode $WorkflowMode
    $expectedTestResult = [string]$contract.modes.$WorkflowMode.testFirstResult
    $testStages = @("implementation", "verification", "review", "done")
    $currentFingerprint = Get-WorkingTreeFingerprint -Root $Root
    $requiredChecks = if ($WorkflowStage -in @("review", "done")) {
        @(
            @($evidence.requiredChecks)
            @(Get-RequiredChecks)
        ) | Select-Object -Unique
    } else {
        @()
    }

    if ($WorkflowStage -in $testStages) {
        if (-not $evidence.testFirst) {
            throw "Task $Value has no test-first evidence. Record it before $WorkflowStage."
        }
        if ([string]$evidence.testFirst.result -ne $expectedTestResult) {
            throw "Task $Value expects the first test to be '$expectedTestResult' in '$WorkflowMode' mode."
        }
        if (-not [string]$evidence.testFirst.command -or
            -not [string]$evidence.testFirst.path -or
            -not [string]$evidence.testFirst.reason) {
            throw "Test-first evidence must include command, path, and expected-behavior reason."
        }
    }

    foreach ($required in $requiredChecks) {
        $check = @($evidence.checks) | Where-Object { [string]$_.name -eq $required } | Select-Object -First 1
        if (-not $check) {
            throw "Required check '$required' was not recorded for task $Value."
        }
        if ([string]$check.result -ne "passed") {
            throw "Required check '$required' is '$($check.result)' for task $Value."
        }
        if (-not [string]$check.fingerprint -or [string]$check.fingerprint -ne $currentFingerprint) {
            throw "Required check '$required' was not run against the current working-tree diff."
        }
    }

    return [pscustomobject][ordered]@{
        valid = $true
        taskId = Get-NormalizedTaskId $Value
        mode = $WorkflowMode
        stage = $WorkflowStage
        branch = $branch
        testFirstResult = if ($evidence.testFirst) { [string]$evidence.testFirst.result } else { $null }
        requiredChecks = @($requiredChecks)
        evidencePath = Get-EvidenceFile -Root $Root -Value $Value
    }
}

function New-PullRequestBody {
    param(
        [Parameter(Mandatory = $true)][string]$Root,
        [Parameter(Mandatory = $true)][string]$Value,
        [Parameter(Mandatory = $true)][string]$WorkflowMode,
        [Parameter(Mandatory = $true)][string]$TaskTitle,
        [Parameter(Mandatory = $true)][int]$TrackingIssueNumber,
        [string]$TaskSummary,
        [string[]]$NewItems = @(),
        [string]$TaskRisk = "No known risk. No checks were skipped."
    )
    $verification = Test-Verification -Root $Root -Value $Value `
        -WorkflowMode $WorkflowMode -WorkflowStage "review"
    $evidence = Get-Evidence -Root $Root -Value $Value -WorkflowMode $WorkflowMode
    $evidence.requiredChecks = @($verification.requiredChecks)
    Save-Evidence -Root $Root -Value $Value -Evidence $evidence | Out-Null
    $summary = if ($TaskSummary) { $TaskSummary } else { "Complete $TaskTitle." }
    $formattedNewItems = if (@($NewItems).Count -gt 0) {
        @($NewItems | ForEach-Object { "- $_" })
    } else {
        @("- $TaskTitle")
    }
    $testNote = if ($WorkflowMode -eq "feature-tdd") {
        "feature-tdd: expected failure recorded, then passed"
    } else {
        "legacy-characterization: existing behavior passed before production changes"
    }
    return @"
## Summary:
$summary

## What's new:
$($formattedNewItems -join "`n")

## Task Id and title:
$(Get-NormalizedTaskId $Value) - $TaskTitle
Closes #$TrackingIssueNumber

## Test-first:
- $testNote.

## Risks:
$TaskRisk
"@
}

$repositoryPath = Get-RepositoryPath

switch ($Action) {
    "guide" {
        $stageGuide = $contract.stages.$Stage
        $modeGuide = $contract.modes.$Mode
        $result = [pscustomobject][ordered]@{
            mode = $Mode
            stage = $Stage
            modePurpose = [string]$modeGuide.purpose
            stagePurpose = [string]$stageGuide.purpose
            testExpectation = [string]$modeGuide.testFirstResult
            exit = [string]$stageGuide.exit
            next = [string]$stageGuide.next
            branchPattern = [string]$contract.branch.pattern
            sessionStrategy = [string]$contract.sessions.strategy
        }
        if ($AsJson) {
            $result | ConvertTo-Json -Depth 5
        } else {
            Write-Output "Mode: $Mode"
            Write-Output "Stage: $Stage"
            Write-Output "Purpose: $($result.modePurpose)"
            Write-Output "Now: $($result.stagePurpose)"
            Write-Output "Test-first expectation: $($result.testExpectation)"
            Write-Output "Exit: $($result.exit)"
            Write-Output "Next: $($result.next)"
            Write-Output "Branch: $($result.branchPattern)"
            Write-Output "Sessions: $($result.sessionStrategy)"
        }
    }
    "branch-name" {
        if (-not $TaskId -or -not $Title) {
            throw "branch-name requires -TaskId and -Title."
        }
        $result = Get-TaskBranch -Value $TaskId -TaskTitle $Title
        if ($AsJson) {
            $result | ConvertTo-Json -Depth 5
        } else {
            Write-Output $result.branch
        }
    }
    "start" {
        if (-not $TaskId -or -not $Title) {
            throw "start requires -TaskId and -Title."
        }
        $branchInfo = Get-TaskBranch -Value $TaskId -TaskTitle $Title
        $resolvedBase = Get-DefaultBranch -Root $repositoryPath
        if (-not $WorktreePath) {
            $repositoryName = Split-Path $repositoryPath -Leaf
            $WorktreePath = Join-Path (Split-Path $repositoryPath -Parent) "$repositoryName-$($branchInfo.taskId)-$($branchInfo.slug)"
        }
        if (Test-Path $WorktreePath) {
            throw "Worktree path already exists: $WorktreePath."
        }
        $previousErrorAction = $ErrorActionPreference
        try {
            $ErrorActionPreference = "Continue"
            $worktreeOutput = & git -C $repositoryPath worktree add -b $branchInfo.branch $WorktreePath $resolvedBase 2>&1
        }
        finally {
            $ErrorActionPreference = $previousErrorAction
        }
        if ($LASTEXITCODE -ne 0) {
            throw "Unable to create task worktree and branch: $($worktreeOutput -join ' ')"
        }
        $resolvedWorktree = (Resolve-Path $WorktreePath).Path
        $evidence = New-Evidence -Value $branchInfo.taskId -Root $resolvedWorktree -WorkflowMode $Mode
        $evidence.title = $Title
        $evidence.branch = $branchInfo.branch
        $evidence.baseBranch = $resolvedBase
        $evidencePath = Save-Evidence -Root $resolvedWorktree -Value $branchInfo.taskId -Evidence $evidence
        $result = [pscustomobject][ordered]@{
            taskId = $branchInfo.taskId
            branch = $branchInfo.branch
            baseBranch = $resolvedBase
            worktree = $resolvedWorktree
            evidencePath = $evidencePath
            nextStage = "test-first"
        }
        if ($AsJson) {
            $result | ConvertTo-Json -Depth 5
        } else {
            Write-Output "Task: $($result.taskId)"
            Write-Output "Branch: $($result.branch)"
            Write-Output "Worktree: $($result.worktree)"
            Write-Output "Next: open one dedicated session in the worktree and record test-first evidence."
        }
    }
    "record-test" {
        if (-not $TaskId -or -not $TestResult -or -not $Command -or -not $TestPath -or -not $Reason) {
            throw "record-test requires -TaskId, -TestResult, -Command, -TestPath, and -Reason."
        }
        Assert-TaskBranch -Root $repositoryPath -Value $TaskId | Out-Null
        $expected = [string]$contract.modes.$Mode.testFirstResult
        if ($TestResult -ne $expected) {
            throw "'$Mode' requires the first test to be '$expected', not '$TestResult'."
        }
        $evidence = Get-Evidence -Root $repositoryPath -Value $TaskId -WorkflowMode $Mode
        $evidence.testFirst = [pscustomobject][ordered]@{
            result = $TestResult
            command = $Command
            path = $TestPath
            reason = $Reason
            recordedAt = (Get-Date).ToUniversalTime().ToString("o")
        }
        $path = Save-Evidence -Root $repositoryPath -Value $TaskId -Evidence $evidence
        Write-Output "Recorded $Mode test-first evidence at $path."
    }
    "record-check" {
        if (-not $TaskId -or -not $CheckName -or -not $CheckResult -or -not $Command) {
            throw "record-check requires -TaskId, -CheckName, -CheckResult, and -Command."
        }
        Assert-TaskBranch -Root $repositoryPath -Value $TaskId | Out-Null
        $evidence = Get-Evidence -Root $repositoryPath -Value $TaskId -WorkflowMode $Mode
        $check = [pscustomobject][ordered]@{
            name = $CheckName
            result = $CheckResult
            command = $Command
            fingerprint = Get-WorkingTreeFingerprint -Root $repositoryPath
            recordedAt = (Get-Date).ToUniversalTime().ToString("o")
        }
        $evidence.checks = @(
            @($evidence.checks) | Where-Object { [string]$_.name -ne $CheckName }
            $check
        )
        $path = Save-Evidence -Root $repositoryPath -Value $TaskId -Evidence $evidence
        Write-Output "Recorded $CheckName=$CheckResult at $path."
    }
    "commit-plan" {
        if (-not $TaskId -or -not $CommitMessage) {
            throw "commit-plan requires -TaskId and -CommitMessage."
        }
        $implementation = Test-Verification -Root $repositoryPath -Value $TaskId `
            -WorkflowMode $Mode -WorkflowStage "implementation"
        $branch = [string]$implementation.branch
        $evidence = Get-Evidence -Root $repositoryPath -Value $TaskId -WorkflowMode $Mode
        $fingerprint = Get-WorkingTreeFingerprint -Root $repositoryPath
        $requiredChecks = @([string[]]$contract.commits.requiredChecks)
        foreach ($required in $requiredChecks) {
            $check = @($evidence.checks) | Where-Object { [string]$_.name -eq $required } | Select-Object -First 1
            if (-not $check -or [string]$check.result -ne "passed") {
                throw "Commit candidate requires a passing '$required' check."
            }
            if ([string]$check.fingerprint -ne $fingerprint) {
                throw "Commit check '$required' was not run against the current working-tree diff."
            }
        }
        $subject = $CommitMessage.Trim()
        $subject = $subject -replace "^CR-\d+:\s*", ""
        if (-not $subject) {
            throw "Commit message subject cannot be empty."
        }
        $files = @(Get-ChangedFiles -Root $repositoryPath)
        if ($files.Count -eq 0) {
            throw "There are no working-tree changes to commit."
        }
        $fullMessage = "$(Get-NormalizedTaskId $TaskId): $subject`n`nCo-authored-by: $($contract.commits.coAuthor)"
        $result = [pscustomobject][ordered]@{
            taskId = Get-NormalizedTaskId $TaskId
            branch = $branch
            message = $fullMessage
            subject = $subject
            files = $files
            diffStat = @(& git -C $repositoryPath diff --stat HEAD --)
            fingerprint = $fingerprint
            requiredChecks = $requiredChecks
            approvalRequired = $true
            committed = $false
            nextAction = "Review the diff and approve the exact files and message before git commit."
        }
        if ($AsJson) {
            $result | ConvertTo-Json -Depth 5
        } else {
            Write-Output "Commit candidate for $($result.taskId)"
            Write-Output "Message: $($result.message.Split("`n")[0])"
            Write-Output "Files:"
            $result.files | ForEach-Object { Write-Output "  $_" }
            if (@($result.diffStat).Count -gt 0) {
                Write-Output "Diff:"
                $result.diffStat | ForEach-Object { Write-Output "  $_" }
            }
            Write-Output "Checks: $($result.requiredChecks -join ', ')"
            Write-Output "No commit was created. Review and explicitly approve this candidate."
        }
    }
    "verify" {
        if (-not $TaskId) {
            throw "verify requires -TaskId."
        }
        $result = Test-Verification -Root $repositoryPath -Value $TaskId `
            -WorkflowMode $Mode -WorkflowStage $Stage
        if ($Stage -in @("review", "done")) {
            $evidence = Get-Evidence -Root $repositoryPath -Value $TaskId -WorkflowMode $Mode
            $evidence.requiredChecks = @($result.requiredChecks)
            Save-Evidence -Root $repositoryPath -Value $TaskId -Evidence $evidence | Out-Null
        }
        if ($AsJson) {
            $result | ConvertTo-Json -Depth 5
        } else {
            Write-Output "Workflow verification passed for $($result.taskId) at stage '$($result.stage)'."
            if (@($result.requiredChecks).Count -gt 0) {
                Write-Output "Checks: $($result.requiredChecks -join ', ')"
            }
        }
    }
    "pr-body" {
        if (-not $TaskId -or -not $Title -or $IssueNumber -le 0) {
            throw "pr-body requires -TaskId, -Title, and -IssueNumber."
        }
        New-PullRequestBody -Root $repositoryPath -Value $TaskId -WorkflowMode $Mode `
            -TaskTitle $Title -TrackingIssueNumber $IssueNumber -TaskSummary $Summary `
            -NewItems $WhatsNew -TaskRisk $Risk
    }
    "pr-payload" {
        if (-not $TaskId -or -not $Title -or $IssueNumber -le 0) {
            throw "pr-payload requires -TaskId, -Title, and -IssueNumber."
        }
        $body = New-PullRequestBody -Root $repositoryPath -Value $TaskId -WorkflowMode $Mode `
            -TaskTitle $Title -TrackingIssueNumber $IssueNumber -TaskSummary $Summary `
            -NewItems $WhatsNew -TaskRisk $Risk
        $evidence = Get-Evidence -Root $repositoryPath -Value $TaskId -WorkflowMode $Mode
        $base = [string]$evidence.baseBranch
        if (-not $base) {
            $base = Get-DefaultBranch -Root $repositoryPath
        }
        if ($base.StartsWith("origin/")) {
            $base = $base.Substring("origin/".Length)
        }
        $githubRepository = Get-GitHubRepository -Root $repositoryPath
        $result = [pscustomobject][ordered]@{
            owner = $githubRepository.owner
            repo = $githubRepository.repo
            title = "[$(Get-NormalizedTaskId $TaskId)] $Title"
            head = Get-CurrentBranch -Root $repositoryPath
            base = $base
            issueNumber = $IssueNumber
            body = $body
        }
        if ($AsJson) {
            $result | ConvertTo-Json -Depth 5
        } else {
            $result
        }
    }
    "complete" {
        if (-not $TaskId -or $PullRequestNumber -le 0 -or -not $PullRequestUrl -or -not $PullRequestState) {
            throw "complete requires -TaskId, -PullRequestNumber, -PullRequestUrl, and -PullRequestState."
        }
        if ($PullRequestState -ne "merged") {
            throw "Task completion requires a merged pull request verified through GitHub MCP; current state is '$PullRequestState'."
        }
        Test-Verification -Root $repositoryPath -Value $TaskId `
            -WorkflowMode $Mode -WorkflowStage "review" | Out-Null
        $evidence = Get-Evidence -Root $repositoryPath -Value $TaskId -WorkflowMode $Mode
        $evidence.status = "done"
        $evidence.pullRequest = [pscustomobject][ordered]@{
            number = $PullRequestNumber
            url = $PullRequestUrl
            state = $PullRequestState
        }
        $evidence.completedAt = (Get-Date).ToUniversalTime().ToString("o")
        $path = Save-Evidence -Root $repositoryPath -Value $TaskId -Evidence $evidence
        $result = [pscustomobject][ordered]@{
            taskId = Get-NormalizedTaskId $TaskId
            status = "done"
            pullRequest = $evidence.pullRequest
            evidencePath = $path
        }
        if ($AsJson) {
            $result | ConvertTo-Json -Depth 5
        } else {
            Write-Output "Task $($result.taskId) is complete after merged pull request #$PullRequestNumber."
        }
    }
}
