[CmdletBinding()]
param(
    [string]$IndexPath,
    [string]$RfcDirectory,
    [string]$GlossaryPath,
    [string]$ReportPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
if (-not $RfcDirectory) {
    $RfcDirectory = Join-Path (Join-Path $repoRoot "docs") "rfcs"
}
if (-not $IndexPath) {
    $IndexPath = Join-Path $RfcDirectory "index.json"
}
if (-not $GlossaryPath) {
    $GlossaryPath = Join-Path (Join-Path $repoRoot "docs") "DOMAIN-GLOSSARY.md"
}
if (-not $ReportPath) {
    $ReportPath = Join-Path (Join-Path (Join-Path $repoRoot "build") "reports") "rfc-summary.json"
}

$errors = [System.Collections.Generic.List[string]]::new()
$allowedStatuses = @("proposed", "accepted", "rejected", "superseded")

function Add-Error {
    param([Parameter(Mandatory = $true)][string]$Message)
    $errors.Add($Message)
}

if (-not (Test-Path $IndexPath)) {
    Add-Error "RFC index is missing: $IndexPath."
}

$index = $null
try {
    if (Test-Path $IndexPath) {
        $index = Get-Content -Raw $IndexPath | ConvertFrom-Json
    }
} catch {
    Add-Error "RFC index is invalid JSON: $($_.Exception.Message)"
}

$entries = @()
$glossaryTerms = @()
if ($index) {
    if ([int]$index.schemaVersion -ne 1) {
        Add-Error "RFC index schemaVersion must be 1."
    }
    $entries = @($index.rfcs)
}
if (-not (Test-Path $GlossaryPath)) {
    Add-Error "Domain glossary is missing: $GlossaryPath."
} else {
    $glossaryContent = Get-Content -Raw $GlossaryPath
    $glossaryTerms = @([regex]::Matches($glossaryContent, "(?m)^## (.+)$") | ForEach-Object { $_.Groups[1].Value.Trim() })
}

$seenIds = @{}
$indexedFiles = @{}
$requiredSections = @(
    "## Context and problem statement",
    "## Decision drivers",
    "## Considered options",
    "## Decision outcome",
    "## Consequences",
    "## Confirmation",
    "## Evidence and confidence"
)

foreach ($entry in $entries) {
    $id = [string]$entry.id
    $fileName = [string]$entry.file
    $status = ([string]$entry.status).Trim().ToLowerInvariant()
    $indexedFile = if ($fileName) { Join-Path $RfcDirectory $fileName } else { $null }

    if ($id -notmatch "^RFC-\d{3}$") {
        Add-Error "RFC id '$id' must use RFC-NNN."
    }
    if ($seenIds.ContainsKey($id)) {
        Add-Error "RFC index contains duplicate id '$id'."
    } else {
        $seenIds[$id] = $true
    }
    if (-not $fileName -or [System.IO.Path]::GetFileName($fileName) -ne $fileName) {
        Add-Error "$id file must be a plain Markdown filename."
    }
    if ($fileName -and $fileName -notlike "$id-*.md") {
        Add-Error "$id file '$fileName' must start with '$id-'."
    }
    if ($indexedFiles.ContainsKey($fileName)) {
        Add-Error "RFC index references file '$fileName' more than once."
    } else {
        $indexedFiles[$fileName] = $true
    }
    if ($allowedStatuses -notcontains $status) {
        Add-Error "$id status '$status' is not supported."
    }
    if (@($entry.issues).Count -eq 0) {
        Add-Error "$id must link at least one CR issue."
    }
    foreach ($issue in @($entry.issues)) {
        if ([string]$issue -notmatch "^CR-\d+$") {
            Add-Error "$id issue '$issue' must use CR-<number>."
        }
    }
    if (@($entry.domainTerms).Count -eq 0) {
        Add-Error "$id must link at least one glossary term."
    }
    foreach ($domainTerm in @($entry.domainTerms)) {
        if ($glossaryTerms -notcontains [string]$domainTerm) {
            Add-Error "$id glossary term '$domainTerm' is missing from DOMAIN-GLOSSARY.md."
        }
    }
    if (@($entry.evidenceCommits).Count -eq 0) {
        Add-Error "$id must record at least one evidence commit."
    }
    if ([bool]$entry.historicalReconstruction -and $status -ne "accepted") {
        Add-Error "$id historical reconstructions must be accepted."
    }

    if (-not $indexedFile -or -not (Test-Path $indexedFile)) {
        Add-Error "$id file '$fileName' does not exist."
        continue
    }

    $content = Get-Content -Raw $indexedFile
    if ($content -notmatch "(?m)^# $([regex]::Escape($id)): ") {
        Add-Error "$id Markdown heading must start with '# ${id}: '."
    }
    if ($content -notmatch "(?mi)^- Status:\s+$([regex]::Escape($status))") {
        Add-Error "$id Markdown status does not match index status '$status'."
    }
    foreach ($section in $requiredSections) {
        if ($content -notmatch "(?m)^$([regex]::Escape($section))\s*$") {
            Add-Error "$id is missing '$section'."
        }
    }
    foreach ($issue in @($entry.issues)) {
        if ($content -notmatch [regex]::Escape([string]$issue)) {
            Add-Error "$id body does not mention linked issue '$issue'."
        }
    }
    if ($status -eq "superseded" -and -not [string]$entry.supersedes) {
        Add-Error "$id is superseded but has no replacement RFC."
    }
}

if (Test-Path $RfcDirectory) {
    foreach ($file in Get-ChildItem $RfcDirectory -Filter "RFC-*.md") {
        if ($file.Name -eq "RFC-TEMPLATE.md") {
            continue
        }
        if (-not $indexedFiles.ContainsKey($file.Name)) {
            Add-Error "RFC file '$($file.Name)' has no index entry."
        }
    }
}

$summary = [pscustomobject][ordered]@{
    valid = $errors.Count -eq 0
    count = $entries.Count
    errorCount = $errors.Count
    errors = @($errors)
}

$reportDirectory = Split-Path $ReportPath -Parent
if ($reportDirectory) {
    New-Item -ItemType Directory -Path $reportDirectory -Force | Out-Null
}
$summary | ConvertTo-Json -Depth 5 | Set-Content -Path $ReportPath -Encoding UTF8

if ($errors.Count -gt 0) {
    Write-Error ($errors -join "`n")
    exit 1
}

Write-Output "RFC catalog valid: $($entries.Count) records."
