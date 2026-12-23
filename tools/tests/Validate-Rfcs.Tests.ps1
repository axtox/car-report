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
  "rfcs": [
    {
      "id": "RFC-001",
      "title": "Car as the primary tracking context",
      "status": "accepted",
      "historicalReconstruction": true,
      "file": "RFC-001-car-primary-tracking-context.md",
      "issues": ["CR-1"],
      "domainTerms": ["Car"],
      "evidenceCommits": ["80d172a"],
      "supersedes": null
    }
  ]
}
"@ | Set-Content -Path $indexPath -Encoding UTF8

    @"
# RFC-001: Car as the primary tracking context

- Status: Accepted (historical reconstruction)
- Related issues: CR-1
- Affected glossary terms: Car

## Context and problem statement
Car scopes operational records.

## Decision drivers
- Scope records.

## Considered options
### Car as parent
- Benefit: explicit ownership.

### Global records
- Risk: ambiguous ownership.

## Decision outcome
Use Car as the parent.

## Consequences
- Good: explicit scope.

## Confirmation
- Foreign keys and onboarding tests.

## Evidence and confidence
- Commit: 80d172a
- Confidence: High for the rule.
"@ | Set-Content -Path (Join-Path $rfcDirectory "RFC-001-car-primary-tracking-context.md") -Encoding UTF8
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
    Remove-Item -LiteralPath (Join-Path $rfcDirectory "RFC-001-car-primary-tracking-context.md")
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
