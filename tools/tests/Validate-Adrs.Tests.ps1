Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$validator = Join-Path $repoRoot "tools\validate-adrs.ps1"
$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) "car-report-adrs-$([Guid]::NewGuid().ToString('N'))"
$adrDirectory = Join-Path $tempRoot "adrs"
$indexPath = Join-Path $adrDirectory "index.json"
$rfcDirectory = Join-Path $tempRoot "rfcs"
$rfcIndexPath = Join-Path $rfcDirectory "index.json"

function Invoke-Validator {
    $previousErrorAction = $ErrorActionPreference
    try {
        $ErrorActionPreference = "Continue"
        & powershell -NoProfile -ExecutionPolicy Bypass -File $validator `
            -IndexPath $indexPath -AdrDirectory $adrDirectory `
            -RfcIndexPath $rfcIndexPath `
            -ReportPath (Join-Path $tempRoot "report.json") *> $null
        return $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorAction
    }
}

function Write-ValidFixture {
    New-Item -ItemType Directory -Path $adrDirectory -Force | Out-Null
    New-Item -ItemType Directory -Path $rfcDirectory -Force | Out-Null
    @"
{
  "schemaVersion": 1,
  "nextNumber": 2,
  "rfcs": []
}
"@ | Set-Content -Path $rfcIndexPath -Encoding UTF8
    @"
{
  "schemaVersion": 1,
  "nextNumber": 2,
  "adrs": [
    {
      "id": "ADR-001",
      "title": "Car as the primary tracking context",
      "status": "accepted",
      "historicalReconstruction": true,
      "file": "ADR-001-car-primary-tracking-context.md",
      "issues": ["CR-1"],
      "domainTerms": ["Car"],
      "testCaseIds": ["CR-ONB-001"],
      "consideredRfcs": [],
      "selectedRfc": null,
      "evidenceCommits": ["80d172a"],
      "supersedes": null
    }
  ]
}
"@ | Set-Content -Path $indexPath -Encoding UTF8
    @"
# ADR-001: Car as the primary tracking context

- Status: Accepted (historical reconstruction)
- Related issues: CR-1
- Affected glossary terms: Car
- Considered RFCs: None
- Selected RFC: None

## Context and problem statement
Car scopes operational records.

## Decision drivers
- Scope records.

## Decision
Use Car as the parent.

## Consequences
- Good: explicit scope.

## Confirmation
- Foreign keys and onboarding tests.

## Evidence and confidence
- Commit: 80d172a
- Confidence: High for the rule.
"@ | Set-Content -Path (Join-Path $adrDirectory "ADR-001-car-primary-tracking-context.md") -Encoding UTF8
}

try {
    Write-ValidFixture
    if ((Invoke-Validator) -ne 0) {
        throw "Expected the valid ADR fixture to pass."
    }

    $index = Get-Content -Raw $indexPath | ConvertFrom-Json
    $index.adrs += $index.adrs[0] | ConvertTo-Json -Depth 5 | ConvertFrom-Json
    $index | ConvertTo-Json -Depth 8 | Set-Content -Path $indexPath -Encoding UTF8
    if ((Invoke-Validator) -eq 0) {
        throw "Expected duplicate ADR IDs to fail."
    }

    Write-ValidFixture
    $index = Get-Content -Raw $indexPath | ConvertFrom-Json
    $index.adrs[0].selectedRfc = "RFC-999"
    $index | ConvertTo-Json -Depth 8 | Set-Content -Path $indexPath -Encoding UTF8
    if ((Invoke-Validator) -eq 0) {
        throw "Expected an unknown selected RFC to fail."
    }

    Write-ValidFixture
    Remove-Item -LiteralPath (Join-Path $adrDirectory "ADR-001-car-primary-tracking-context.md")
    if ((Invoke-Validator) -eq 0) {
        throw "Expected a missing ADR file to fail."
    }

    Write-Output "ADR validator tests passed."
}
finally {
    if (Test-Path $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force
    }
}
