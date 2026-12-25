[CmdletBinding()]
param(
    [string]$CatalogPath,
    [string]$TraceabilityPath,
    [string]$InputContractsPath,
    [string]$ReportPath,
    [switch]$Release
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$scriptRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
$repoRoot = (Resolve-Path (Join-Path $scriptRoot "..")).Path
if (-not $CatalogPath) {
    $CatalogPath = Join-Path (Join-Path $repoRoot "qa") "features"
}
if (-not $TraceabilityPath) {
    $TraceabilityPath = Join-Path (Join-Path $repoRoot "qa") "traceability.json"
}
if (-not $InputContractsPath) {
    $InputContractsPath = Join-Path (Join-Path $repoRoot "qa") "ui-input-contracts.json"
}
if (-not $ReportPath) {
    $ReportPath = Join-Path (Join-Path (Join-Path $repoRoot "build") "reports") "test-catalog-summary.json"
}
$errors = New-Object System.Collections.Generic.List[string]
$scenarios = New-Object System.Collections.Generic.List[object]
$seenIds = @{}
$allowedLayers = @("unit", "integration", "ui", "device", "system", "contract")
$allowedFlavors = @("foss", "full", "both")
$allowedStatuses = @("automated", "planned")
$allowedPriorities = @("P0", "P1", "P2")

function Add-Error {
    param([Parameter(Mandatory = $true)][string]$Message)
    $errors.Add($Message)
}

function Get-ScenarioTags {
    param([string[]]$Tags)
    return $Tags | ForEach-Object { $_.TrimStart("@") }
}

function Resolve-RepositoryPath {
    param([Parameter(Mandatory = $true)][string]$RelativePath)
    $normalized = $RelativePath.Replace("/", [IO.Path]::DirectorySeparatorChar)
    $normalized = $normalized.Replace("\", [IO.Path]::DirectorySeparatorChar)
    return Join-Path $repoRoot $normalized
}

if (-not (Test-Path $CatalogPath)) {
    Add-Error "Feature catalog directory does not exist: $CatalogPath"
}
if (-not (Test-Path $TraceabilityPath)) {
    Add-Error "Traceability file does not exist: $TraceabilityPath"
}
if (-not (Test-Path $InputContractsPath)) {
    Add-Error "UI input contracts file does not exist: $InputContractsPath"
}

$featureFiles = @()
if (Test-Path $CatalogPath) {
    $featureFiles = @(Get-ChildItem -Path $CatalogPath -Recurse -Filter "*.feature" -File)
}
if ($featureFiles.Count -eq 0) {
    Add-Error "No Gherkin feature files were found under $CatalogPath"
}

$traceability = @{}
if (Test-Path $TraceabilityPath) {
    try {
        $rawTraceability = Get-Content -Raw $TraceabilityPath | ConvertFrom-Json
        foreach ($property in $rawTraceability.PSObject.Properties) {
            $traceability[$property.Name] = $property.Value
        }
    }
    catch {
        Add-Error "Traceability file is not valid JSON: $($_.Exception.Message)"
    }
}

$inputContracts = @{}
if (Test-Path $InputContractsPath) {
    try {
        $rawContracts = @((Get-Content -Raw $InputContractsPath | ConvertFrom-Json))
        foreach ($contract in $rawContracts) {
            $id = [string]$contract.id
            $layout = [string]$contract.layout
            $resourceId = [string]$contract.resourceId
            $inputType = [string]$contract.inputType
            if (-not $id -or -not $layout -or -not $resourceId -or -not $inputType) {
                Add-Error "Every UI input contract requires id, layout, resourceId, and inputType."
                continue
            }
            if ($inputContracts.ContainsKey($id)) {
                Add-Error "UI input contract '$id' is duplicated."
                continue
            }
            $layoutPath = Resolve-RepositoryPath -RelativePath $layout
            if (-not (Test-Path $layoutPath)) {
                Add-Error "$id references a missing layout: $layout"
                continue
            }
            [xml]$layoutXml = Get-Content -Raw $layoutPath
            $androidNamespace = "http://schemas.android.com/apk/res/android"
            $namespaces = New-Object System.Xml.XmlNamespaceManager($layoutXml.NameTable)
            $namespaces.AddNamespace("android", $androidNamespace)
            $field = $layoutXml.SelectSingleNode(
                "//*[@android:id='@+id/$resourceId']",
                $namespaces
            )
            if (-not $field) {
                Add-Error "$id cannot find @$resourceId in $layout"
                continue
            }
            $actualInputType = $field.GetAttribute("inputType", $androidNamespace)
            if ($actualInputType -ne $inputType) {
                Add-Error "$id expects inputType '$inputType' but $layout defines '$actualInputType'."
                continue
            }
            if (@($contract.rejectedInput).Count -eq 0) {
                Add-Error "$id must record at least one rejected input."
                continue
            }
            $inputContracts[$id] = $contract
        }
    }
    catch {
        Add-Error "UI input contracts file is not valid JSON/XML: $($_.Exception.Message)"
    }
}

foreach ($featureFile in $featureFiles) {
    $pendingTags = New-Object System.Collections.Generic.List[string]
    $lines = Get-Content $featureFile.FullName
    for ($index = 0; $index -lt $lines.Count; $index++) {
        $line = $lines[$index].Trim()
        if ($line -match "^Feature:") {
            $pendingTags.Clear()
            continue
        }
        if ($line -match "^Background:|^Rule:|^Examples:") {
            $pendingTags.Clear()
            continue
        }
        if ($line.StartsWith("@")) {
            foreach ($tag in $line.Split([char[]]@(" ", "`t"), [StringSplitOptions]::RemoveEmptyEntries)) {
                $pendingTags.Add($tag)
            }
            continue
        }
        if ($line -match "^Scenario( Outline)?:") {
            $tags = Get-ScenarioTags -Tags @($pendingTags)
            $scenarioIds = @($tags | Where-Object { $_ -match "^CR-[A-Z0-9-]+-\d{3}$" })
            $priorities = @($tags | Where-Object { $allowedPriorities -contains $_ })
            $flavors = @($tags | Where-Object { $allowedFlavors -contains $_ })
            $statuses = @($tags | Where-Object { $allowedStatuses -contains $_ })
            $layers = @($tags | Where-Object { $allowedLayers -contains $_ })
            $name = ($line -replace "^Scenario( Outline)?:", "").Trim()
            $location = "$($featureFile.Name):$($index + 1)"

            if ($scenarioIds.Count -ne 1) {
                Add-Error "$location '$name' must have exactly one @CR-<AREA>-NNN tag."
            }
            if ($priorities.Count -ne 1) {
                Add-Error "$location '$name' must have exactly one priority tag: @P0, @P1, or @P2."
            }
            if ($flavors.Count -ne 1) {
                Add-Error "$location '$name' must have exactly one flavor tag: @both, @foss, or @full."
            }
            if ($statuses.Count -ne 1) {
                Add-Error "$location '$name' must have exactly one status tag: @automated or @planned."
            }
            if ($layers.Count -lt 1) {
                Add-Error "$location '$name' must identify at least one test layer."
            }

            if ($scenarioIds.Count -eq 1) {
                $id = $scenarioIds[0]
                if ($seenIds.ContainsKey($id)) {
                    Add-Error "$location '$name' duplicates scenario id $id from $($seenIds[$id])."
                } else {
                    $seenIds[$id] = $location
                }
                $scenarios.Add([pscustomobject]@{
                    Id = $id
                    Name = $name
                    File = $featureFile.FullName
                    Location = $location
                    Priority = if ($priorities.Count -eq 1) { $priorities[0] } else { $null }
                    Flavor = if ($flavors.Count -eq 1) { $flavors[0] } else { $null }
                    Status = if ($statuses.Count -eq 1) { $statuses[0] } else { $null }
                    Layers = $layers
                    Tags = $tags
                })
            }
            $pendingTags.Clear()
        }
    }
}

foreach ($scenario in $scenarios) {
    if (-not $traceability.ContainsKey($scenario.Id)) {
        Add-Error "$($scenario.Location) '$($scenario.Name)' has no traceability entry for $($scenario.Id)."
        continue
    }

    $entry = $traceability[$scenario.Id]
    $entryStatus = [string]$entry.status
    $entryFlavor = [string]$entry.flavor
    $entryLayer = [string]$entry.layer
    if ($allowedStatuses -notcontains $entryStatus -or $entryStatus -ne $scenario.Status) {
        Add-Error "$($scenario.Id) traceability status '$entryStatus' must match @$($scenario.Status)."
    }
    if ($allowedFlavors -notcontains $entryFlavor -or $entryFlavor -ne $scenario.Flavor) {
        Add-Error "$($scenario.Id) traceability flavor '$entryFlavor' must match @$($scenario.Flavor)."
    }
    if (-not $entryLayer -or $scenario.Layers -notcontains $entryLayer) {
        Add-Error "$($scenario.Id) traceability layer '$entryLayer' must be present in its scenario tags."
    }
    $inputContractProperty = $entry.PSObject.Properties["inputContracts"]
    if ($inputContractProperty) {
        foreach ($inputContractId in @($inputContractProperty.Value)) {
            if (-not $inputContracts.ContainsKey([string]$inputContractId)) {
                Add-Error "$($scenario.Id) references unknown UI input contract '$inputContractId'."
            }
        }
    }

    $implementations = @($entry.implementation)
    if ($entryStatus -eq "automated") {
        if ($implementations.Count -eq 0) {
            Add-Error "$($scenario.Id) is automated but has no implementation path."
        }
        if (-not [string]$entry.ci) {
            Add-Error "$($scenario.Id) is automated but has no CI gate."
        }
        foreach ($implementation in $implementations) {
            $implementationPath = Resolve-RepositoryPath -RelativePath ([string]$implementation)
            if (-not (Test-Path $implementationPath)) {
                Add-Error "$($scenario.Id) implementation does not exist: $implementation"
            }
        }
    }

    if ($Release -and $entryStatus -eq "planned") {
        Add-Error "$($scenario.Id) is $($scenario.Priority) behavior but remains @planned for release."
    }
}

foreach ($unknownId in $traceability.Keys) {
    if (-not $seenIds.ContainsKey([string]$unknownId)) {
        Add-Error "Traceability entry $unknownId has no matching Gherkin scenario."
    }
}

$automated = @($scenarios | Where-Object { $_.Status -eq "automated" }).Count
$planned = @($scenarios | Where-Object { $_.Status -eq "planned" }).Count
$releaseGaps = @(
    $scenarios |
        Where-Object { $_.Status -eq "planned" } |
        ForEach-Object { $_.Id }
)
$summary = [pscustomobject][ordered]@{
    featureFiles = $featureFiles.Count
    scenarios = $scenarios.Count
    inputContracts = $inputContracts.Count
    automated = $automated
    planned = $planned
    releaseGaps = $releaseGaps
    errors = @($errors)
    valid = ($errors.Count -eq 0)
}

$reportDirectory = Split-Path -Parent $ReportPath
if ($reportDirectory -and -not (Test-Path $reportDirectory)) {
    New-Item -ItemType Directory -Path $reportDirectory -Force | Out-Null
}
$summary | ConvertTo-Json -Depth 4 | Set-Content -Encoding UTF8 $ReportPath

if ($errors.Count -gt 0) {
    $errorPreview = @($errors | Select-Object -First 12)
    $message = "Feature catalog validation failed:`n- " + ($errorPreview -join "`n- ")
    if ($errors.Count -gt $errorPreview.Count) {
        $message += "`n- ... $($errors.Count - $errorPreview.Count) more; see $ReportPath"
    }
    Write-Error $message
    exit 1
}

Write-Output "Feature catalog valid: $($featureFiles.Count) files, $($scenarios.Count) scenarios, $automated automated, $planned planned."
if ($planned -gt 0) {
    Write-Warning "$planned scenarios are documented but not yet automated."
}
