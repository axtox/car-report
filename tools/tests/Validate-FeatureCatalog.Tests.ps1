Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$validator = Join-Path $repoRoot "tools\validate-feature-catalog.ps1"
$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("car-report-catalog-" + [guid]::NewGuid())

function Invoke-Validator {
    param(
        [Parameter(Mandatory = $true)][string]$Catalog,
        [Parameter(Mandatory = $true)][string]$Traceability,
        [string]$InputContracts,
        [switch]$Release
    )

    $arguments = @(
        "-NoProfile",
        "-File", $validator,
        "-CatalogPath", $Catalog,
        "-TraceabilityPath", $Traceability
    )
    if ($InputContracts) {
        $arguments += @("-InputContractsPath", $InputContracts)
    }
    if ($Release) {
        $arguments += "-Release"
    }

    $command = if (Get-Command "pwsh" -ErrorAction SilentlyContinue) {
        "pwsh"
    } else {
        "powershell"
    }
    $previousErrorAction = $ErrorActionPreference
    $ErrorActionPreference = "Continue"
    try {
        & $command @arguments *> $null
        return $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $previousErrorAction
    }
}

function Assert-Equal {
    param(
        [Parameter(Mandatory = $true)]$Actual,
        [Parameter(Mandatory = $true)]$Expected,
        [Parameter(Mandatory = $true)][string]$Message
    )
    if ($Actual -ne $Expected) {
        throw "$Message (expected $Expected, actual $Actual)"
    }
}

try {
    New-Item -ItemType Directory -Path $tempRoot | Out-Null
    $featureDir = Join-Path $tempRoot "features"
    $traceability = Join-Path $tempRoot "traceability.json"
    New-Item -ItemType Directory -Path $featureDir | Out-Null

    @"
Feature: Validation fixture

  @CR-TEST-001 @P0 @both @unit @automated
  Scenario: An automated contract has traceability
    Given a complete scenario
    Then it is accepted
"@ | Set-Content -Encoding UTF8 (Join-Path $featureDir "valid.feature")
    '{"CR-TEST-001":{"status":"automated","layer":"unit","flavor":"both","implementation":["tools\\tests\\Validate-FeatureCatalog.Tests.ps1"],"ci":"catalog"}}' |
        Set-Content -Encoding UTF8 $traceability

    $exitCode = Invoke-Validator -Catalog $featureDir -Traceability $traceability
    Assert-Equal -Actual $exitCode -Expected 0 -Message "Valid catalog should pass"

    $inputContracts = Join-Path $tempRoot "input-contracts.json"
    $layout = "app/src/main/res/layout/fragment_data_detail_car.xml"
    $contracts = @(
        [pscustomobject]@{ id = "UI-TEST-NAME"; layout = $layout; resourceId = "edt_name"; inputType = "text"; rejectedInput = @("empty after trimming") },
        [pscustomobject]@{ id = "UI-TEST-MILEAGE"; layout = $layout; resourceId = "edt_initial_mileage"; inputType = "number"; rejectedInput = @("-") }
    )
    ConvertTo-Json -InputObject $contracts | Set-Content -Encoding UTF8 $inputContracts
    $exitCode = Invoke-Validator -Catalog $featureDir -Traceability $traceability -InputContracts $inputContracts
    Assert-Equal -Actual $exitCode -Expected 0 -Message "Multiple UI input contracts should each be validated"

    $contracts[1].inputType = "text"
    ConvertTo-Json -InputObject $contracts | Set-Content -Encoding UTF8 $inputContracts
    $exitCode = Invoke-Validator -Catalog $featureDir -Traceability $traceability -InputContracts $inputContracts
    Assert-Equal -Actual $exitCode -Expected 1 -Message "An invalid second UI input contract should fail"

    @"

  @CR-TEST-001 @P1 @both @unit @planned
  Scenario: Duplicate identifier
    Given the duplicate id
    Then validation fails
"@ | Add-Content -Encoding UTF8 (Join-Path $featureDir "valid.feature")

    $exitCode = Invoke-Validator -Catalog $featureDir -Traceability $traceability
    Assert-Equal -Actual $exitCode -Expected 1 -Message "Duplicate scenario id should fail"

    @"
Feature: Release fixture

  @CR-TEST-002 @P2 @both @unit @planned
  Scenario: Known work is not automated
    Given a documented release gap
    Then the release gate fails
"@ | Set-Content -Encoding UTF8 (Join-Path $featureDir "release.feature")
    '{"CR-TEST-001":{"status":"automated","layer":"unit","flavor":"both","implementation":["tools\\tests\\Validate-FeatureCatalog.Tests.ps1"],"ci":"catalog"},"CR-TEST-002":{"status":"planned","layer":"unit","flavor":"both","implementation":[],"ci":null}}' |
        Set-Content -Encoding UTF8 $traceability

    @"
Feature: Validation fixture

  @CR-TEST-001 @P0 @both @unit @automated
  Scenario: An automated contract has traceability
    Given a complete scenario
    Then it is accepted
"@ | Set-Content -Encoding UTF8 (Join-Path $featureDir "valid.feature")

    $exitCode = Invoke-Validator -Catalog $featureDir -Traceability $traceability
    Assert-Equal -Actual $exitCode -Expected 0 -Message "Regular catalog validation permits planned release work"

    $exitCode = Invoke-Validator -Catalog $featureDir -Traceability $traceability -Release
    Assert-Equal -Actual $exitCode -Expected 1 -Message "Release validation should reject every planned scenario"

    Write-Output "Feature catalog validator tests passed."
}
finally {
    if (Test-Path $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force
    }
}
