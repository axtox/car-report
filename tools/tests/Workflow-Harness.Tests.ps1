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
    Assert-True ([string]$contract.tracking.issueTitleFormat -eq "CR-<issue-number>: <issue-name>") `
        "GitHub issue titles must include the CR task ID."
    Assert-True ([int]$contract.issueTemplate.title.featureNameMaxLength -eq 50) `
        "Feature names must be limited to 50 characters."
    Assert-True ([int]$contract.issueTemplate.body.summaryMaxCharacters -eq 600) `
        "Issue summaries must stay concise."
    Assert-True ([int]$contract.issueTemplate.body.totalMaxCharacters -eq 4000) `
        "Unified issue bodies must stay bounded."
    Assert-True ([int]$contract.issueTemplate.body.useCasesMax -eq 5) `
        "Issue use cases must remain bounded."
    Assert-True ([int]$contract.issueTemplate.body.specificationMax -eq 8) `
        "Issue specification bullets must remain bounded."
    Assert-True ($contract.issueTemplate.singleFeaturePerIssue -eq $true) `
        "Each issue must contain one feature."
    Assert-True ($contract.issueTemplate.body.sections -contains "Domain context") `
        "The unified issue contract must include domain context."
    Assert-True ($contract.issueTemplate.body.sections -contains "Architecture") `
        "The unified issue contract must include optional RFC proposals and an accepted ADR."
    Assert-True ([int]$contract.issueTemplate.body.domainModelsMax -eq 3) `
        "Issue domain context must stay concise."
    Assert-True ([int]$contract.issueTemplate.body.rfcIdsMax -eq 5) `
        "Issue RFC proposal references must stay bounded."
    Assert-True ([int]$contract.issueTemplate.body.adrIdsMax -eq 5) `
        "Issue ADR decision references must stay bounded."
    Assert-True ([string]$contract.stages.idea.next -eq "decomposition") `
        "Idea discussion must precede feature issue specification."
    Assert-True ([string]$contract.stages.decomposition.next -eq "test-design") `
        "Feature issue specification must precede test design."
    Assert-True ([string]$contract.stages."test-design".next -eq "architecture") `
        "Reviewed test cases must precede architecture selection."
    Assert-True ([string]$contract.stages.architecture.next -eq "ready") `
        "Architecture selection must precede Definition of Ready and production code."
    Assert-True ([string]$contract.issueLifecycle.historical.planningStatus -eq "Done") `
        "Historical records must be completed."
    Assert-True ([string]$contract.issueLifecycle.historical.state -eq "closed") `
        "Historical records must be closed."
    Assert-True ([string]$contract.issueLifecycle.historical.assigneePolicy -eq "original-implementer-when-assignable") `
        "Historical records must only assign authors who are valid repository assignees."
    Assert-True ([string]$contract.issueLifecycle.active.assigneePolicy -eq "current-maintainer") `
        "New active issues must be assigned to the current maintainer."
    Assert-True ($contract.issueLifecycle.active.defaultAssignees -contains "axtox") `
        "New active issues must be assigned to axtox."
    Assert-True ([bool]$contract.github.issueWrite.alwaysIncludeTitle -eq $true) `
        "GitHub MCP issue updates must always include the canonical title."
    Assert-True ([bool]$contract.github.issueWrite.verifyAfterWrite -eq $true) `
        "GitHub MCP issue writes must be verified by a read after the write."
    Assert-True (
        [bool]$contract.github.issueWrite.clearAssigneesForUnassignableHistorical -eq $true
    ) "Historical GitHub issues with an unassignable author must explicitly clear assignees."
    Assert-True ($contract.testing.qaMatrix -contains "equivalence classes") `
        "The proposed QA matrix must be part of the workflow contract."
    Assert-True ($contract.testing.qaMatrix -contains "foss/full flavor matrix") `
        "The QA matrix must cover both product flavors."
    Assert-True ($contract.commits.autoCommit -eq $false) "Workflow must not auto-commit."
    Assert-True ($contract.commits.requiresUserApproval -eq $true) "Every commit must require user approval."
    $issueTemplate = Get-Content -Raw (Join-Path $repoRoot ".github\ISSUE_TEMPLATE\car-report-task.yml")
    Assert-True ($issueTemplate -match "(?m)^  - type: dropdown\r?$" ) "Issue form must define structured task fields."
    Assert-True ($issueTemplate -match "CR-<issue-number>") "Issue form must document CR task IDs."
    foreach ($requiredLabel in @(
        "Summary",
        "Domain model summary",
        "User use cases",
        "Specification",
        "Test case references",
        "RFC proposal references",
        "ADR decision references",
        "Introduces an architecture decision",
        "Scope",
        "Constraints",
        "Author profile"
    )) {
        Assert-True ($issueTemplate -match [regex]::Escape("label: $requiredLabel")) `
            "Issue form is missing '$requiredLabel'."
    }
    Assert-True (-not ($issueTemplate -match "Original implementation author")) `
        "Issue form must not contain a historical-only implementation section."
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
    $gradleWrapper = Get-Content -Raw (Join-Path $repoRoot "gradle\wrapper\gradle-wrapper.properties")
    Assert-True ($gradleWrapper -match "gradle-4\.10\.1-all\.zip") `
        "The legacy AGP 3.3.1 app must keep the Gradle 4.10.1 characterization baseline."
    Assert-True ((Get-Content -Raw (Join-Path $repoRoot "tools\android-harness.ps1")) -match
        "candidateMajor -eq [`$]major") "Harness must ignore an incompatible ambient JAVA_HOME."
    $plannerTools = Get-Content -Raw (Join-Path $repoRoot ".github\agents\android-planner.agent.md")
    $taskTools = Get-Content -Raw (Join-Path $repoRoot ".github\agents\android-task.agent.md")
    Assert-True ($plannerTools -match [regex]::Escape("github/issue_write")) `
        "Planner must use the existing GitHub MCP issue tool."
    Assert-True ($plannerTools -match [regex]::Escape("github/sub_issue_write")) `
        "Planner must use the existing GitHub MCP hierarchy tool."
    Assert-True ($taskTools -match [regex]::Escape("github/create_pull_request")) `
        "Task agent must use the existing GitHub MCP PR tool."
    Assert-True (-not ($taskTools -match [regex]::Escape("github/issue_write"))) `
        "Task agent must delegate issue writes to the planner."
    Assert-True (-not ($taskTools -match [regex]::Escape("github/merge_pull_request"))) `
        "Task agent must not be allowed to auto-merge."
    Assert-True ($plannerTools -match [regex]::Escape("github/get_commit")) `
        "Planner must map git authorship through GitHub commit metadata."
    Assert-True ($plannerTools -match [regex]::Escape("github/update_issue_status")) `
        "Planner must set historical records to Done."
    Assert-True ($plannerTools -match "Completed Successfully") `
        "Planner must continue after interactive MCP completion."
    Assert-True ($plannerTools -match "assignees: \[\]") `
        "Planner must explicitly clear historical assignees."
    $legacyAgent = Get-Content -Raw (Join-Path $repoRoot ".github\agents\car-report-legacy.agent.md")
    Assert-True ($legacyAgent -match "historical") "Legacy entry agent must handle historical records."
    Assert-True ($legacyAgent -match "risk-based coverage") "Legacy entry agent must preserve the QA matrix."
    Assert-True ($legacyAgent -match "android-architect") "Legacy entry agent must delegate ADR reconstruction."
    $featureAgent = Get-Content -Raw (Join-Path $repoRoot ".github\agents\car-report-feature.agent.md")
    Assert-True ($featureAgent -match "android-architect") "Feature entry agent must delegate RFC and ADR work."
    Assert-True (-not ($featureAgent -match [regex]::Escape("github/issue_write"))) `
        "Feature entry agent must delegate issue writes to the planner."
    $architectAgent = Get-Content -Raw (Join-Path $repoRoot ".github\agents\android-architect.agent.md")
    Assert-True (-not ($architectAgent -match [regex]::Escape("github/issue_write"))) `
        "Architecture designer must delegate issue writes to the planner."
    $testAgent = Get-Content -Raw (Join-Path $repoRoot ".github\agents\android-test-engineer.agent.md")
    Assert-True ($testAgent -match "blocked value") "Test agent must not invent impossible UI input."
    Assert-True ($testAgent -match "stylus") "Test agent must avoid machine-specific stylus input."
    Assert-True (Test-Path (Join-Path $repoRoot ".agents\skills\architecture-design\SKILL.md")) `
        "The architecture skill must describe RFC proposals followed by an ADR."
    Assert-True (-not (Test-Path (Join-Path $repoRoot ".agents\skills\architecture-rfc\SKILL.md"))) `
        "The old decision-as-RFC skill must not remain."

    $historicalIssue = & $workflow issue-payload -RecordType "historical" `
        -IssueNumber 1 -Title "Onboarding" -OriginalAuthor "frigus02" `
        -AuthorName "Jan Kühle" `
        -Summary "On first launch, the user creates the initial car or leaves without persisted data." `
        -UseCases @(
            "As a driver, I can create my first car and enter the app."
            "As a driver, I can cancel onboarding without creating data."
        ) `
        -Specification @(
            "Given no car exists, the app shows the first-start screen."
            "When a valid car is saved, onboarding completes."
            "When onboarding is cancelled, no car is created."
        ) `
        -DomainModels @(
            "Car - primary tracking context for one vehicle. Stores name, color, initial mileage and suspension date; refuelings, costs and reminders belong to it."
        ) `
        -TestCaseIds @("CR-ONB-001", "CR-ONB-002") `
        -AdrIds @("ADR-001") `
        -Flavor "both" -InScope "First-car onboarding" -OutScope "Later car management" `
        -EvidenceCommit "838a7be2538d1a65a1bb7ff0afb271550d4ce684cbc5d69e3051d1c4631fe49f" `
        -AsJson | ConvertFrom-Json
    Assert-True ($historicalIssue.title -eq "CR-1: Onboarding") "Historical issue title is not canonical."
    Assert-True ($historicalIssue.githubUpdate.method -eq "update") `
        "Issue payload must include a complete GitHub update operation."
    Assert-True ($historicalIssue.githubUpdate.issue_number -eq 1) `
        "GitHub update operation must retain the existing issue number."
    Assert-True ($historicalIssue.githubUpdate.title -eq "CR-1: Onboarding") `
        "GitHub update operation must always include the canonical title."
    Assert-True ($historicalIssue.state -eq "closed") "Historical issue payload must close the issue."
    Assert-True ($historicalIssue.stateReason -eq "completed") "Historical issue must close as completed."
    Assert-True ($historicalIssue.planningStatus -eq "Done") "Historical issue planning status must be Done."
    Assert-True (@($historicalIssue.assignees).Count -eq 0) `
        "Unconfirmed or external original authors must be left unassigned."
    Assert-True (-not ($historicalIssue.assignees -contains "axtox")) `
        "Historical records must not fall back to the active maintainer."
    Assert-True (@($historicalIssue.githubUpdate.assignees).Count -eq 0) `
        "The GitHub update operation must explicitly clear historical assignees."
    Assert-True ($historicalIssue.originalAuthor -eq "frigus02") "Historical evidence must record original author."
    Assert-True ($historicalIssue.attribution -eq "@frigus02") `
        "Original author must remain visible as issue attribution."
    Assert-True ($historicalIssue.authorLine -eq "Author: [Jan Kühle](https://github.com/frigus02)") `
        "Author must be one plain linked footer line."
    $issueBodyLines = @($historicalIssue.body -split "\r?\n")
    Assert-True ($issueBodyLines -contains "## Summary") "Issue body is missing Summary."
    Assert-True ($historicalIssue.body -match "Car - primary tracking context") `
        "Issue Summary must explain the relevant domain model."
    Assert-True ($issueBodyLines -contains "## Architecture") "Issue body is missing linked architecture records."
    Assert-True ($historicalIssue.body -match "\[ADR-001\]\(docs/adrs/ADR-001-car-primary-tracking-context\.md\)") `
        "Issue must link ADR-001 to its relative repository file."
    Assert-True ($issueBodyLines -contains "## User use cases") "Issue body is missing user use cases."
    Assert-True ($issueBodyLines -contains "## Specification") "Issue body is missing specification."
    Assert-True ($issueBodyLines -contains "## Test cases") "Issue body is missing test references."
    Assert-True ($issueBodyLines -contains "## Scope") "Issue body is missing scope."
    Assert-True ($historicalIssue.body.Length -le [int]$contract.issueTemplate.body.totalMaxCharacters) `
        "Unified issue body exceeds the configured total limit."
    Assert-True (-not ($historicalIssue.body -match "(?m)^## Historical")) `
        "Historical-only headings violate the unified template."
    Assert-True (-not ($historicalIssue.body -match "(?m)^## Original implementation")) `
        "Original implementation headings violate the unified template."
    Assert-True (-not ($historicalIssue.body -match "(?m)^## Author")) `
        "Author footer must not be a section heading."
    Assert-True (@($historicalIssue.testCaseIds) -contains "CR-ONB-001") `
        "Issue must reference repository test case IDs."

    $assignableHistoricalIssue = & $workflow issue-payload -RecordType "historical" `
        -IssueNumber 3 -Title "Assignable original author" -OriginalAuthor "legacy-contributor" `
        -AuthorName "Legacy Contributor" `
        -Summary "A historical feature exists." `
        -UseCases @("As a user, I can use the existing feature.") `
        -Specification @("The existing feature remains available.", "Its result stays compatible.") `
        -TestCaseIds @("CR-ONB-001") `
        -AdrIds @("ADR-001") `
        -Flavor "both" -InScope "Existing behavior" -OutScope "New behavior" `
        -EvidenceCommit "681ca05" -OriginalAuthorAssignable -AsJson | ConvertFrom-Json
    Assert-True ($assignableHistoricalIssue.assignees -contains "legacy-contributor") `
        "Confirmed repository collaborator should be assignable."
    Assert-True (-not ($assignableHistoricalIssue.assignees -contains "axtox")) `
        "Historical assignment must come only from the mapped original author."

    $activeIssue = & $workflow issue-payload -RecordType "active" `
        -IssueNumber 2 -Title "Onboarding validation" `
        -AuthorName "axtox" `
        -Summary "Validate required first-car fields before saving." `
        -UseCases @("As a driver, I see why an invalid first car cannot be saved.") `
        -Specification @(
            "Given a required field is empty, saving is rejected."
            "When the field is corrected, saving succeeds."
            "The behavior is preserved in both flavors."
        ) `
        -TestCaseIds @("CR-ONB-001") `
        -Flavor "both" -InScope "First-car validation" -OutScope "Other car editing" `
        -AsJson | ConvertFrom-Json
    Assert-True ($activeIssue.title -eq "CR-2: Onboarding validation") `
        "Active issue title is not canonical."
    Assert-True ($activeIssue.state -eq "open") "Active issue payload must remain open."
    Assert-True ($activeIssue.planningStatus -eq "Backlog") "Active issue payload must start in Backlog."
    Assert-True ($activeIssue.assignees -contains "axtox") "Active issue must be assigned to the maintainer."
    Assert-True ($activeIssue.authorLine -eq "Author: [axtox](https://github.com/axtox)") `
        "New issue must identify the current maintainer."
    Assert-True (-not ($activeIssue.body -match "(?m)^## Architecture\r?$")) `
        "Issues without an architecture dependency must omit the optional Architecture section."

    Assert-Throws {
        & $workflow issue-payload -RecordType "active" -IssueNumber 4 `
            -Title "This feature name is intentionally longer than fifty characters" `
            -AuthorName "axtox" -Summary "Summary" -UseCases @("Use case") `
            -Specification @("One", "Two") -TestCaseIds @("CR-ONB-001") `
            -Flavor "both" -InScope "In" -OutScope "Out"
    }

    Assert-Throws {
        & $workflow issue-payload -RecordType "active" -IssueNumber 5 `
            -Title "Unknown test" -AuthorName "axtox" -Summary "Summary" `
            -UseCases @("Use case") -Specification @("One", "Two") `
            -TestCaseIds @("CR-NOT-FOUND-999") -Flavor "both" -InScope "In" -OutScope "Out"
    }

    Assert-Throws {
        & $workflow issue-payload -RecordType "active" -IssueNumber 8 `
            -Title "Unknown RFC" -AuthorName "axtox" -Summary "Summary" `
            -UseCases @("Use case") -Specification @("One", "Two") `
            -TestCaseIds @("CR-ONB-001") -RfcIds @("RFC-999") `
            -Flavor "both" -InScope "In" -OutScope "Out"
    }

    Assert-Throws {
        & $workflow issue-payload -RecordType "active" -IssueNumber 9 `
            -Title "Unknown ADR" -AuthorName "axtox" -Summary "Summary" `
            -UseCases @("Use case") -Specification @("One", "Two") `
            -TestCaseIds @("CR-ONB-001") -AdrIds @("ADR-999") -ArchitectureDecision `
            -Flavor "both" -InScope "In" -OutScope "Out"
    }

    $pendingArchitecture = & $workflow issue-payload -RecordType "active" -IssueNumber 11 `
        -Title "Pending architecture" -AuthorName "axtox" -Summary "Summary" `
        -UseCases @("Use case") -Specification @("One", "Two") `
        -TestCaseIds @("CR-ONB-001") -ArchitectureDecision `
        -Flavor "both" -InScope "In" -OutScope "Out" -AsJson | ConvertFrom-Json
    Assert-True ($pendingArchitecture.planningStatus -eq "Refining") `
        "An issue requiring architecture must remain Refining before an ADR is accepted."
    Assert-True ($pendingArchitecture.body -match "Architecture decision pending") `
        "Pending architecture must be visible in the issue."

    Assert-Throws {
        & $workflow issue-payload -RecordType "active" -IssueNumber 10 `
            -Title "Unknown domain term" -AuthorName "axtox" -Summary "Summary" `
            -DomainModels @("Spaceship - an undefined domain concept") `
            -UseCases @("Use case") -Specification @("One", "Two") `
            -TestCaseIds @("CR-ONB-001") -Flavor "both" -InScope "In" -OutScope "Out"
    }

    $missingTests = & $workflow issue-payload -RecordType "active" -IssueNumber 6 `
        -Title "Missing tests" -AuthorName "axtox" -Summary "Summary" `
        -UseCases @("Use case") -Specification @("One", "Two") `
        -TestCaseIds @("MISSING") `
        -Flavor "both" -InScope "In" -OutScope "Out" -AsJson | ConvertFrom-Json
    Assert-True ($missingTests.planningStatus -eq "Refining") `
        "An issue without approved test references must remain in Refining."
    Assert-True ($missingTests.body -match "Create one scenario at a time") `
        "Missing tests must have an explicit reviewed-creation instruction."

    $testEnvironmentPath = Join-Path $repoRoot ".github\android-test-environment.json"
    Assert-True (Test-Path $testEnvironmentPath) "The deterministic Android test environment is missing."
    $testEnvironment = Get-Content -Raw $testEnvironmentPath | ConvertFrom-Json
    Assert-True ([int]$testEnvironment.emulator.apiLevel -eq 36) `
        "Local and CI Android tests must pin the emulator API."
    Assert-True ([string]$testEnvironment.emulator.profile -eq "medium_phone") `
        "Android tests must pin the emulator profile."
    Assert-True ([string]$testEnvironment.inputMethod.defaultIme -eq
        "com.google.android.inputmethod.latin/com.android.inputmethod.latin.LatinIME") `
        "Android tests must pin a keyboard IME and avoid stylus input."
    Assert-True ([string]$testEnvironment.inputMethod.configurationFrequency -eq "once per emulator") `
        "Input-method configuration must not repeat for every test run."
    Assert-True ([string]$testEnvironment.host.timeZone -eq "UTC") `
        "Local JVM tests must pin the host-independent timezone."
    $androidHarness = Get-Content -Raw (Join-Path $repoRoot "tools\android-harness.ps1")
    Assert-True ($androidHarness -match "prepare-device") `
        "Android harness must expose deterministic device preparation."
    Assert-True ($androidHarness -match "configure-device") `
        "Android harness must expose one-time device configuration."
    $prepareDeviceScript = Get-Content -Raw (Join-Path $repoRoot "tools\prepare-android-test-device.ps1")
    Assert-True ($prepareDeviceScript -match "cmd.*locale.*set-app-locales") `
        "Android harness must pin the app locale."
    Assert-True ($prepareDeviceScript -match "ime.*set") `
        "Android harness must pin the interaction IME."
    Assert-True ($prepareDeviceScript -match 'if \(\$ConfigureInputMethod\)') `
        "IME discovery and disablement must run only during explicit one-time configuration."
    Assert-True ($androidHarness.Contains(".maestro\flows\smoke")) `
        "Maestro must target the top-level smoke flow directory."

    $inputContractsPath = Join-Path $repoRoot "qa\ui-input-contracts.json"
    Assert-True (Test-Path $inputContractsPath) "UI input contracts are missing."
    $inputContracts = Get-Content -Raw $inputContractsPath | ConvertFrom-Json
    $mileageContract = $inputContracts | Where-Object {
        [string]$_.id -eq "UI-CAR-INITIAL-MILEAGE"
    } | Select-Object -First 1
    Assert-True ($null -ne $mileageContract) "The initial-mileage UI contract is missing."
    Assert-True ([string]$mileageContract.inputType -eq "number") `
        "The initial-mileage contract must reflect its number inputType."
    Assert-True ($mileageContract.rejectedInput -contains "-") `
        "The negative-mileage test must exercise a blocked minus sign, not an impossible validator input."

    $nextRfc = & $workflow next-rfc-id -AsJson | ConvertFrom-Json
    Assert-True ($nextRfc.id -eq "RFC-002") "RFC numbering must advance from the repository index."
    $nextAdr = & $workflow next-adr-id -AsJson | ConvertFrom-Json
    Assert-True ($nextAdr.id -eq "ADR-002") "ADR numbering must advance from the repository index."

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
