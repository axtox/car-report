Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$router = Join-Path (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path "tools\route-android-task.ps1"
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$policy = Get-Content -Raw (Join-Path (Join-Path $repoRoot ".github") "agent-routing.json") | ConvertFrom-Json

function Assert-Route {
    param(
        [Parameter(Mandatory = $true)][string]$Task,
        [Parameter(Mandatory = $true)][string]$Agent,
        [Parameter(Mandatory = $true)][string]$Tier,
        [string]$Model
    )

    $result = & $router -Task $Task -AsJson | ConvertFrom-Json
    if ($result.agent -ne $Agent -or $result.tier -ne $Tier) {
        throw "Unexpected route for '$Task': agent=$($result.agent), tier=$($result.tier); expected $Agent/$Tier."
    }
    if ($Model -and $result.model -ne $Model) {
        throw "Unexpected model for '$Task': model=$($result.model); expected $Model."
    }
    if ($result.model -ne [string]$policy.tiers.$Tier.model) {
        throw "Tier model mismatch for ${Tier}: route=$($result.model), policy=$($policy.tiers.$Tier.model)."
    }

    $agentDirectory = Resolve-Path (Join-Path (Join-Path $repoRoot ".github") "agents")
    $agentFile = Join-Path $agentDirectory.Path "$Agent.agent.md"
    $agentModel = Get-Content $agentFile |
        Where-Object { $_ -match "^model:\s+(.+)$" } |
        ForEach-Object { $Matches[1].Trim() } |
        Select-Object -First 1
    $profileModel = [string]$policy.profiles.$Agent.model
    if ($agentModel -ne $profileModel) {
        throw "Model profile mismatch for ${Agent}: policy=$profileModel, frontmatter=$agentModel."
    }
}

Assert-Route -Task "Correct a typo in the task template" -Agent "android-task" -Tier "economy" -Model "mai-code-2-flash"
Assert-Route -Task "Describe an idea, refine the outcome, and decompose it into an epic, feature, and backlog tasks" -Agent "android-planner" -Tier "balanced" -Model "gpt-6-luna"
Assert-Route -Task "Plan a new feature and its task breakdown" -Agent "android-planner" -Tier "balanced" -Model "gpt-6-luna"
Assert-Route -Task "Write an RFC to choose the Android persistence technology" -Agent "android-architect" -Tier "deep" -Model "mai-code-2"
Assert-Route -Task "Record the chosen persistence path in an ADR after comparing options" -Agent "android-architect" -Tier "deep" -Model "mai-code-2"
Assert-Route -Task "Reconstruct the architectural decision from git history and code" -Agent "android-architect" -Tier "deep" -Model "mai-code-2"
Assert-Route -Task "Write characterization unit tests for calculator conversions" -Agent "android-test-engineer" -Tier "economy" -Model "mai-code-2-flash"
Assert-Route -Task "Write a unit test plan for calculator conversions" -Agent "android-test-engineer" -Tier "economy" -Model "mai-code-2-flash"
Assert-Route -Task "Design P0 migration and backup tests for CSV restore" -Agent "android-test-architect" -Tier "balanced" -Model "gpt-6-luna"
Assert-Route -Task "Implement a Compose screen with a ViewModel and navigation" -Agent "android-modernizer" -Tier "balanced" -Model "gpt-6-luna"
Assert-Route -Task "Migrate Room v11 through Room 3 while preserving every historical database upgrade" -Agent "android-modernizer" -Tier "deep" -Model "mai-code-2"
Assert-Route -Task "Review exported intents and database backup for a data loss or security regression" -Agent "android-reviewer" -Tier "deep" -Model "mai-code-2"

$agentDirectory = Resolve-Path (Join-Path (Join-Path $repoRoot ".github") "agents")
$plannerTools = Get-Content -Raw (Join-Path $agentDirectory.Path "android-planner.agent.md")
$taskTools = Get-Content -Raw (Join-Path $agentDirectory.Path "android-task.agent.md")
if ($plannerTools -notmatch [regex]::Escape("github/issue_write")) {
    throw "The planner agent must be allowed to create and update GitHub issues through MCP."
}
if ($plannerTools -notmatch [regex]::Escape("github/get_commit")) {
    throw "The planner must map introducing commits to GitHub author profiles."
}
if ($plannerTools -notmatch [regex]::Escape("github/update_issue_status")) {
    throw "The planner must close historical records with planning status Done."
}
if ($plannerTools -notmatch [regex]::Escape("github/list_repository_collaborators")) {
    throw "The planner must check whether the original author is assignable."
}
if ($taskTools -notmatch [regex]::Escape("github/create_pull_request")) {
    throw "The task agent must be allowed to create GitHub pull requests through MCP."
}

$allAgentFiles = @(Get-ChildItem $agentDirectory.Path -Filter "*.agent.md")
$visibleAgents = @($allAgentFiles | Where-Object {
    $content = Get-Content -Raw $_.FullName
    $content -notmatch "(?m)^user-invocable:\s*false\s*$"
})
if (@($visibleAgents).Count -ne 2) {
    throw "Expected exactly two user-facing agents; found $($visibleAgents -join ', ')."
}
$visibleNames = @($visibleAgents | ForEach-Object {
    (Get-Content -Raw $_.FullName) -match "(?m)^name:\s*(.+)$" | Out-Null
    $Matches[1].Trim()
} | Sort-Object)
if (($visibleNames -join "|") -ne "Car Report Feature|Car Report Legacy") {
    throw "Unexpected visible agents: $($visibleNames -join ', ')."
}
foreach ($hiddenName in @(
    "android-planner",
    "android-task",
    "android-test-engineer",
    "android-test-architect",
    "android-architect",
    "android-modernizer",
    "android-reviewer"
)) {
    $hiddenProfile = Get-Content -Raw (Join-Path $agentDirectory.Path "$hiddenName.agent.md")
    if ($hiddenProfile -notmatch "(?m)^user-invocable:\s*false\s*$") {
        throw "Specialist '$hiddenName' must be hidden from the user agent picker."
    }
}

$inaccessibleModels = @(
    $policy.tiers.PSObject.Properties | ForEach-Object { [string]$_.Value.model }
    $policy.profiles.PSObject.Properties | ForEach-Object { [string]$_.Value.model }
) | Where-Object { $_ -like "oaicopilot/*" }
if (@($inaccessibleModels).Count -gt 0) {
    throw "Routing policy still contains inaccessible models: $($inaccessibleModels -join ", ")."
}
$outdatedModels = @(
    $policy.tiers.PSObject.Properties | ForEach-Object { [string]$_.Value.model }
    $policy.profiles.PSObject.Properties | ForEach-Object { [string]$_.Value.model }
) | Where-Object { $_ -in @("gpt-5.4-mini", "gpt-5.6-luna") }
if (@($outdatedModels).Count -gt 0) {
    throw "Routing policy still contains outdated December 2026 model choices: $($outdatedModels -join ", ")."
}

Write-Output "Android task router tests passed."
