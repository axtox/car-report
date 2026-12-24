Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$validator = Join-Path $repoRoot "tools\validate-rfcs.ps1"
$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) "car-report-rfcs-$([Guid]::NewGuid().ToString('N'))"
$rfcDirectory = Join-Path $tempRoot "rfcs"
$indexPath = Join-Path $rfcDirectory "index.json"

function Invoke-Validator {
    $previousErrorAction = $ErrorActionPreference
    try {
        $ErrorActionPreference = "Continue"
        & powershell -NoProfile -ExecutionPolicy Bypass -File $validator `
            -IndexPath $indexPath -RfcDirectory $rfcDirectory `
            -ReportPath (Join-Path $tempRoot "report.json") *> $null
        return $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorAction
    }
}

function Write-ValidFixture {
    New-Item -ItemType Directory -Path $rfcDirectory -Force | Out-Null
    @"
{
  "schemaVersion": 1,
  "nextNumber": 3,
  "rfcs": [
    {
      "id": "RFC-002",
      "title": "Car as the primary tracking context",
      "status": "proposed",
      "file": "RFC-002-car-primary-tracking-context.md",
      "issues": ["CR-1"],
      "domainTerms": ["Car"],
      "testCaseIds": ["CR-ONB-001"]
    }
  ]
}
"@ | Set-Content -Path $indexPath -Encoding UTF8

    @"
# RFC-002: Car as the primary tracking context

- Status: Proposed
- Related issues: CR-1
- Affected glossary terms: Car

## Context and problem statement
Car scopes operational records.

## Decision drivers
- Scope records.

## Proposal
Use Car as the parent.

## Benefits
- Explicit ownership.

## Costs and risks
- Car deletion affects dependent records.

## Compatibility and migration
- Preserve foreign-key ownership and migration behavior.

## Evaluation
- Confirm foreign keys and onboarding tests.

## Evidence and open questions
- Code evidence: Car entity references.
- Open question: confirm aggregate invariants.
"@ | Set-Content -Path (Join-Path $rfcDirectory "RFC-002-car-primary-tracking-context.md") -Encoding UTF8
}

try {
    Write-ValidFixture
    if ((Invoke-Validator) -ne 0) {
        throw "Expected the valid RFC fixture to pass."
    }

    $index = Get-Content -Raw $indexPath | ConvertFrom-Json
    $index.rfcs += $index.rfcs[0] | ConvertTo-Json -Depth 5 | ConvertFrom-Json
    $index | ConvertTo-Json -Depth 8 | Set-Content -Path $indexPath -Encoding UTF8
    if ((Invoke-Validator) -eq 0) {
        throw "Expected duplicate RFC IDs to fail."
    }

    Write-ValidFixture
    $index = Get-Content -Raw $indexPath | ConvertFrom-Json
    $index.rfcs[0].domainTerms = @("UnknownTerm")
    $index | ConvertTo-Json -Depth 8 | Set-Content -Path $indexPath -Encoding UTF8
    if ((Invoke-Validator) -eq 0) {
        throw "Expected an undefined glossary term to fail."
    }

    Write-ValidFixture
    $index = Get-Content -Raw $indexPath | ConvertFrom-Json
    $index.rfcs[0].status = "accepted"
    $index | ConvertTo-Json -Depth 8 | Set-Content -Path $indexPath -Encoding UTF8
    $content = Get-Content -Raw (Join-Path $rfcDirectory "RFC-002-car-primary-tracking-context.md")
    $content = $content -replace "- Status: Proposed", "- Status: Accepted"
    Set-Content -Path (Join-Path $rfcDirectory "RFC-002-car-primary-tracking-context.md") -Value $content -Encoding UTF8
    if ((Invoke-Validator) -eq 0) {
        throw "Expected accepted RFC decisions to fail; accepted decisions belong in ADRs."
    }

    Write-ValidFixture
    Remove-Item -LiteralPath (Join-Path $rfcDirectory "RFC-002-car-primary-tracking-context.md")
    if ((Invoke-Validator) -eq 0) {
        throw "Expected a missing RFC file to fail."
    }

    Write-Output "RFC validator tests passed."
}
finally {
    if (Test-Path $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force
    }
}
