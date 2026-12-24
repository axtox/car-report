[CmdletBinding()]
param(
    [string]$IndexPath,
    [string]$RfcDirectory,
    [string]$AdrIndexPath,
    [string]$GlossaryPath,
    [string]$TraceabilityPath,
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
if (-not $AdrIndexPath) {
    $AdrIndexPath = Join-Path (Join-Path (Join-Path $repoRoot "docs") "adrs") "index.json"
}
if (-not $GlossaryPath) {
    $GlossaryPath = Join-Path (Join-Path $repoRoot "docs") "DOMAIN-GLOSSARY.md"
}
if (-not $TraceabilityPath) {
    $TraceabilityPath = Join-Path (Join-Path $repoRoot "qa") "traceability.json"
}
if (-not $ReportPath) {
    $ReportPath = Join-Path (Join-Path (Join-Path $repoRoot "build") "reports") "rfc-summary.json"
}

$errors = [System.Collections.Generic.List[string]]::new()
$allowedStatuses = @("proposed", "selected", "rejected", "withdrawn")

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
$knownTestIds = @()
if ($index) {
    if ([int]$index.schemaVersion -ne 1) {
        Add-Error "RFC index schemaVersion must be 1."
    }
    $entries = @($index.rfcs)
    $nextNumber = [int]$index.nextNumber
    $maxNumber = @($entries | ForEach-Object {
        if ([string]$_.id -match "^RFC-(\d{3})$") { [int]$Matches[1] }
    } | Sort-Object | Select-Object -Last 1)
    $requiredNext = if ($maxNumber) { [int]$maxNumber[0] + 1 } else { 2 }
    if ($nextNumber -ne $requiredNext) {
        Add-Error "RFC index nextNumber must be $requiredNext."
    }
}
if (-not (Test-Path $GlossaryPath)) {
    Add-Error "Domain glossary is missing: $GlossaryPath."
} else {
    $glossaryContent = Get-Content -Raw $GlossaryPath
    $glossaryTerms = @([regex]::Matches($glossaryContent, "(?m)^## (.+)$") | ForEach-Object { $_.Groups[1].Value.Trim() })
}
if (-not (Test-Path $TraceabilityPath)) {
    Add-Error "Test traceability is missing: $TraceabilityPath."
} else {
    try {
        $traceability = Get-Content -Raw $TraceabilityPath | ConvertFrom-Json
        $knownTestIds = @($traceability.PSObject.Properties.Name)
    } catch {
        Add-Error "Test traceability is invalid JSON: $($_.Exception.Message)"
    }
}
$adrIndex = $null
if (Test-Path $AdrIndexPath) {
    try {
        $adrIndex = Get-Content -Raw $AdrIndexPath | ConvertFrom-Json
    } catch {
        Add-Error "ADR index is invalid JSON: $($_.Exception.Message)"
    }
}

$seenIds = @{}
$indexedFiles = @{}
$requiredSections = @(
    "## Context and problem statement",
    "## Decision drivers",
    "## Proposal",
    "## Benefits",
    "## Costs and risks",
    "## Compatibility and migration",
    "## Evaluation",
    "## Evidence and open questions"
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
    if (@($entry.testCaseIds).Count -eq 0) {
        Add-Error "$id must link at least one reviewed test case."
    }
    foreach ($testCaseId in @($entry.testCaseIds)) {
        if ($knownTestIds -notcontains [string]$testCaseId) {
            Add-Error "$id test case '$testCaseId' is missing from traceability."
        }
    }
    $decisionAdrProperty = $entry.PSObject.Properties["decisionAdr"]
    $decisionAdrId = if ($decisionAdrProperty) { [string]$decisionAdrProperty.Value } else { "" }
    if ($status -eq "selected" -or $status -eq "rejected") {
        if (-not $decisionAdrId) {
            Add-Error "$id status '$status' requires a deciding ADR."
        } elseif (-not $adrIndex) {
            Add-Error "$id references $decisionAdrId but the ADR index is unavailable."
        } else {
            $decisionAdr = @($adrIndex.adrs | Where-Object {
                [string]$_.id -eq $decisionAdrId
            } | Select-Object -First 1)
            if ($decisionAdr.Count -eq 0) {
                Add-Error "$id references unknown ADR '$decisionAdrId'."
            } elseif (@($decisionAdr[0].consideredRfcs) -notcontains $id) {
                Add-Error "$id is not listed by ADR '$decisionAdrId'."
            } elseif ($status -eq "selected" -and [string]$decisionAdr[0].selectedRfc -ne $id) {
                Add-Error "$id is selected but ADR '$decisionAdrId' selects another RFC."
            } elseif ($status -eq "rejected" -and [string]$decisionAdr[0].selectedRfc -eq $id) {
                Add-Error "$id is rejected but ADR '$decisionAdrId' marks it selected."
            }
        }
    } elseif ($decisionAdrId) {
        Add-Error "$id status '$status' cannot link a deciding ADR yet."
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
    if ($status -eq "selected" -or $status -eq "rejected") {
        if ($decisionAdrId -and $content -notmatch [regex]::Escape($decisionAdrId)) {
            Add-Error "$id body does not mention deciding ADR '$decisionAdrId'."
        }
    }
}

$migrationProperty = $index.PSObject.Properties["migrations"]
$migrations = if ($migrationProperty) { @($migrationProperty.Value) } else { @() }
foreach ($migration in $migrations) {
    if ([string]$migration.id -notmatch "^RFC-\d{3}$" -or
        [string]$migration.renamedTo -notmatch "^ADR-\d{3}$") {
        Add-Error "RFC migration '$($migration.id)' must map RFC-NNN to ADR-NNN."
    }
    if ($seenIds.ContainsKey([string]$migration.id)) {
        Add-Error "Migrated RFC '$($migration.id)' cannot be reused as a proposal."
    }
    if ($adrIndex -and -not @($adrIndex.adrs | Where-Object {
        [string]$_.id -eq [string]$migration.renamedTo
    })) {
        Add-Error "Migrated RFC '$($migration.id)' maps to missing ADR '$($migration.renamedTo)'."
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

Write-Output "RFC proposal catalog valid: $($entries.Count) records."
