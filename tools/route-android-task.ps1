[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Task,

    [switch]$AsJson
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$policyPath = Join-Path (Join-Path $repoRoot ".github") "agent-routing.json"
$policy = Get-Content -Raw $policyPath | ConvertFrom-Json
$taskText = $Task.ToLowerInvariant()

$reviewPattern = "\breview\b|\baudit\b|\bcode review\b|\bcheck (the )?(diff|pr)\b"
$architecturePattern = "\brfc\b|\badr\b|\barchitecture (decision|design|option|options|proposal)\b|\badoption\b|\btechnology choice\b|\bchoose (a|the) (database|database engine|persistence|framework|architecture)\b|\breconstruct.*(architecture|decision)\b|\btrade[- ]?off(s)?\b"
$planningPattern = "\bidea\b|\bbacklog\b|\bepic(s)?\b|\bdecompos(e|ition)\b|\brefin(e|ement)\b|\bdefinition of ready\b|\bdiscover(y)?\b|\bplan (a|an|this|the) (new )?(feature|epic|idea|backlog)\b|\btask breakdown\b|\bnew feature\b|\bfeature request\b"
$testPattern = "\btest(s|ing)?\b|\bcharacteriz(e|ation)\b|\btdd\b|\bgherkin\b|\bfixture\b|\bcoverage\b"
$deepPattern = "\bmigration\b|\bmigrate\b|\bdatabase\b|\broom\b|\bschema\b|\bcsv\b|\bbackup\b|\brestore\b|\bsync(hronization)?\b|\bauth(entication)?\b|\bsecurity\b|\bpermission(s)?\b|\bintent(s)?\b|\bdata loss\b|\bdestructive\b|\bgoogle drive\b|\brelease-critical\b"
$balancedPattern = "\bcompose\b|\bviewmodel\b|\bnavigation\b|\bworkmanager\b|\bfeature\b|\brefactor\b|\bkotlin\b|\bmulti-file\b|\bintegration\b|\bdebug\b|\bperformance\b"

$tier = "economy"
$agent = "android-task"
$reason = "Bounded, low-risk work can use the smallest capable routing profile."

if ($taskText -match $reviewPattern) {
    $tier = if ($taskText -match $deepPattern) { "deep" } else { "balanced" }
    $agent = "android-reviewer"
    $reason = "Review work uses an independent profile; risk keywords select the deep profile."
} elseif ($taskText -match $architecturePattern) {
    $tier = "deep"
    $agent = "android-architect"
    $reason = "RFC proposal comparison, accepted ADRs, technology choices, and historical decision reconstruction use the deep design profile."
} elseif ($taskText -match $planningPattern) {
    $tier = "balanced"
    $agent = "android-planner"
    $reason = "Idea refinement and task decomposition need product, dependency, and acceptance-criteria reasoning."
} elseif ($taskText -match $testPattern) {
    if ($taskText -match $deepPattern) {
        $agent = "android-test-architect"
        $tier = "balanced"
        $reason = "Risk-sensitive test design uses a stronger test specialist before implementation."
    } else {
        $agent = "android-test-engineer"
        $tier = "economy"
        $reason = "Clear test work is isolated to the smallest capable test specialist."
    }
} elseif ($taskText -match $deepPattern) {
    $agent = "android-modernizer"
    $tier = "deep"
    $reason = "The task can affect persistence, compatibility, security, release behavior, or user data."
} elseif ($taskText -match $balancedPattern) {
    $agent = "android-modernizer"
    $tier = "balanced"
    $reason = "The task is a multi-file implementation but does not require release-decision reasoning."
}

$result = [pscustomobject][ordered]@{
    task = $Task
    tier = $tier
    model = [string]$policy.tiers.$tier.model
    agent = $agent
    maxWorkingFiles = [int]$policy.tiers.$tier.maxWorkingFiles
    maxReplyBullets = [int]$policy.tiers.$tier.maxReplyBullets
    reason = $reason
}

if ($AsJson) {
    $result | ConvertTo-Json -Compress
} else {
    Write-Output "Agent: $($result.agent)"
    Write-Output "Tier:  $($result.tier)"
    Write-Output "Model: $($result.model)"
    Write-Output "Limit: $($result.maxWorkingFiles) working files before checkpoint/escalation"
    Write-Output "Reply: at most $($result.maxReplyBullets) concise result bullets"
    Write-Output "Why:   $($result.reason)"
}
