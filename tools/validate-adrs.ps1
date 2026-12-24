[CmdletBinding()]
param(
    [string]$IndexPath,
    [string]$AdrDirectory,
    [string]$RfcIndexPath,
    [string]$GlossaryPath,
    [string]$TraceabilityPath,
    [string]$ReportPath
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
if (-not $AdrDirectory) {
    $AdrDirectory = Join-Path (Join-Path $repoRoot "docs") "adrs"
}
if (-not $IndexPath) {
    $IndexPath = Join-Path $AdrDirectory "index.json"
}
if (-not $RfcIndexPath) {
    $RfcIndexPath = Join-Path (Join-Path (Join-Path $repoRoot "docs") "rfcs") "index.json"
}
if (-not $GlossaryPath) {
    $GlossaryPath = Join-Path (Join-Path $repoRoot "docs") "DOMAIN-GLOSSARY.md"
}
if (-not $TraceabilityPath) {
    $TraceabilityPath = Join-Path (Join-Path $repoRoot "qa") "traceability.json"
}
if (-not $ReportPath) {
    $ReportPath = Join-Path (Join-Path (Join-Path $repoRoot "build") "reports") "adr-summary.json"
}

$errors = [System.Collections.Generic.List[string]]::new()

function Add-Error {
    param([Parameter(Mandatory = $true)][string]$Message)
    $errors.Add($Message)
}

$index = $null
$rfcIndex = $null
try {
    if (Test-Path $IndexPath) {
        $index = Get-Content -Raw $IndexPath | ConvertFrom-Json
    } else {
        Add-Error "ADR index is missing: $IndexPath."
    }
} catch {
    Add-Error "ADR index is invalid JSON: $($_.Exception.Message)"
}
try {
    if (Test-Path $RfcIndexPath) {
        $rfcIndex = Get-Content -Raw $RfcIndexPath | ConvertFrom-Json
    } else {
        Add-Error "RFC index is missing: $RfcIndexPath."
    }
} catch {
    Add-Error "RFC index is invalid JSON: $($_.Exception.Message)"
}

$entries = @()
$glossaryTerms = @()
$knownTestIds = @()
if ($index) {
    if ([int]$index.schemaVersion -ne 1) {
        Add-Error "ADR index schemaVersion must be 1."
    }
    $entries = @($index.adrs)
    $maxNumber = @($entries | ForEach-Object {
        if ([string]$_.id -match "^ADR-(\d{3})$") { [int]$Matches[1] }
    } | Sort-Object | Select-Object -Last 1)
    $requiredNext = if ($maxNumber) { [int]$maxNumber[0] + 1 } else { 1 }
    if ([int]$index.nextNumber -ne $requiredNext) {
        Add-Error "ADR index nextNumber must be $requiredNext."
    }
}
if (-not (Test-Path $GlossaryPath)) {
    Add-Error "Domain glossary is missing: $GlossaryPath."
} else {
    $glossary = Get-Content -Raw $GlossaryPath
    $glossaryTerms = @([regex]::Matches($glossary, "(?m)^## (.+)$") |
        ForEach-Object { $_.Groups[1].Value.Trim() })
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

$seenIds = @{}
$indexedFiles = @{}
$allowedStatuses = @("accepted", "superseded")
$requiredSections = @(
    "## Context and problem statement",
    "## Decision drivers",
    "## Decision",
    "## Consequences",
    "## Confirmation",
    "## Evidence and confidence"
)

foreach ($entry in $entries) {
    $id = [string]$entry.id
    $fileName = [string]$entry.file
    $status = ([string]$entry.status).Trim().ToLowerInvariant()
    $indexedFile = if ($fileName) { Join-Path $AdrDirectory $fileName } else { $null }

    if ($id -notmatch "^ADR-\d{3}$") {
        Add-Error "ADR id '$id' must use ADR-NNN."
    }
    if ($seenIds.ContainsKey($id)) {
        Add-Error "ADR index contains duplicate id '$id'."
    } else {
        $seenIds[$id] = $true
    }
    if (-not $fileName -or [IO.Path]::GetFileName($fileName) -ne $fileName) {
        Add-Error "$id file must be a plain Markdown filename."
    }
    if ($fileName -and $fileName -notlike "$id-*.md") {
        Add-Error "$id file '$fileName' must start with '$id-'."
    }
    if ($indexedFiles.ContainsKey($fileName)) {
        Add-Error "ADR index references file '$fileName' more than once."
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
            Add-Error "$id glossary term '$domainTerm' is missing."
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
    if ([bool]$entry.historicalReconstruction -and
        @($entry.evidenceCommits).Count -eq 0) {
        Add-Error "$id historical reconstruction requires evidence commits."
    }

    $consideredRfcs = @($entry.consideredRfcs)
    $selectedRfc = [string]$entry.selectedRfc
    if ($selectedRfc -and $consideredRfcs -notcontains $selectedRfc) {
        Add-Error "$id selected RFC '$selectedRfc' is not in considered RFCs."
    }
    if ($consideredRfcs.Count -gt 0 -and -not $selectedRfc) {
        Add-Error "$id has considered RFCs but no selected RFC."
    }
    foreach ($rfcId in $consideredRfcs) {
        if (-not $rfcIndex) {
            Add-Error "$id references $rfcId but the RFC index is unavailable."
            continue
        }
        $rfc = @($rfcIndex.rfcs | Where-Object { [string]$_.id -eq [string]$rfcId } |
            Select-Object -First 1)
        if ($rfc.Count -eq 0) {
            Add-Error "$id references unknown RFC '$rfcId'."
        } elseif ([string]$rfc[0].decisionAdr -ne $id) {
            Add-Error "RFC '$rfcId' does not point back to $id."
        } elseif ([string]$rfcId -eq $selectedRfc -and
                ([string]$rfc[0].status).ToLowerInvariant() -ne "selected") {
            Add-Error "$id selected RFC '$rfcId' is not marked Selected."
        } elseif ([string]$rfcId -ne $selectedRfc -and
                ([string]$rfc[0].status).ToLowerInvariant() -ne "rejected") {
            Add-Error "$id unselected RFC '$rfcId' is not marked Rejected."
        }
    }
    if ($selectedRfc -and -not $consideredRfcs) {
        Add-Error "$id selected RFC must also be considered."
    }
    if ($status -eq "superseded" -and -not [string]$entry.supersededBy) {
        Add-Error "$id is superseded but has no replacement ADR."
    }

    if (-not $indexedFile -or -not (Test-Path $indexedFile)) {
        Add-Error "$id file '$fileName' does not exist."
        continue
    }
    $content = Get-Content -Raw $indexedFile
    if ($content -notmatch "(?m)^# $([regex]::Escape($id)): ") {
        Add-Error "$id Markdown heading must start with '# ${id}: '."
    }
    $expectedStatus = if ([bool]$entry.historicalReconstruction) {
        "Accepted \(historical reconstruction\)"
    } elseif ($status -eq "accepted") {
        "Accepted"
    } else {
        "Superseded"
    }
    if ($content -notmatch "(?mi)^- Status:\s+$expectedStatus") {
        Add-Error "$id Markdown status does not match the index."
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
    foreach ($rfcId in $consideredRfcs) {
        if ($content -notmatch [regex]::Escape([string]$rfcId)) {
            Add-Error "$id body does not mention considered RFC '$rfcId'."
        }
    }
}

if (Test-Path $AdrDirectory) {
    foreach ($file in Get-ChildItem $AdrDirectory -Filter "ADR-*.md") {
        if ($file.Name -eq "ADR-TEMPLATE.md") {
            continue
        }
        if (-not $indexedFiles.ContainsKey($file.Name)) {
            Add-Error "ADR file '$($file.Name)' has no index entry."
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
Write-Output "ADR decision catalog valid: $($entries.Count) records."
