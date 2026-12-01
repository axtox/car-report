[CmdletBinding()]
param(
    [string]$Version = "2.13.0"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"
$env:MAESTRO_CLI_NO_ANALYTICS = "1"
$env:MAESTRO_CLI_ANALYSIS_NOTIFICATION_DISABLED = "true"

$installRoot = Join-Path $env:USERPROFILE ".maestro"
$launcher = Join-Path $installRoot "bin\maestro.bat"
if (-not (Test-Path $launcher)) {
    $launcher = Join-Path $installRoot "bin\maestro"
}

if (Test-Path $launcher) {
    $currentVersion = (& $launcher --version 2>$null | Select-Object -Last 1)
    if ($LASTEXITCODE -eq 0 -and $currentVersion -match [regex]::Escape($Version)) {
        Write-Output "Maestro $Version is already installed at $launcher."
        exit 0
    }
}

$releaseRoot = "https://github.com/mobile-dev-inc/Maestro/releases/download/cli-$Version"
$tempRoot = Join-Path ([IO.Path]::GetTempPath()) ("maestro-" + [guid]::NewGuid())
$archive = Join-Path $tempRoot "maestro.zip"
$checksums = Join-Path $tempRoot "checksums_sha256.txt"

try {
    New-Item -ItemType Directory -Path $tempRoot | Out-Null
    Write-Output "Downloading Maestro $Version..."
    Invoke-WebRequest -Uri "$releaseRoot/checksums_sha256.txt" -OutFile $checksums
    Invoke-WebRequest -Uri "$releaseRoot/maestro.zip" -OutFile $archive

    $expectedHash = ((Get-Content $checksums) -join "`n") |
        Select-String -Pattern "([0-9a-f]{64})\s+maestro\.zip" |
        ForEach-Object { $_.Matches[0].Groups[1].Value } |
        Select-Object -First 1
    if (-not $expectedHash) {
        throw "Maestro checksum was not found in the release checksum file."
    }
    $actualHash = (Get-FileHash $archive -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualHash -ne $expectedHash.ToLowerInvariant()) {
        throw "Maestro checksum mismatch. Expected $expectedHash, received $actualHash."
    }

    $expanded = Join-Path $tempRoot "expanded"
    Expand-Archive -LiteralPath $archive -DestinationPath $expanded -Force
    $installedLauncher = Get-ChildItem $expanded -Recurse -File |
        Where-Object { $_.Name -in @("maestro", "maestro.bat") } |
        Select-Object -First 1
    if (-not $installedLauncher) {
        throw "The downloaded Maestro archive did not contain a CLI launcher."
    }

    $binDirectory = Split-Path -Parent $installedLauncher.FullName
    $sourceRoot = Split-Path -Parent $binDirectory
    if (Test-Path $installRoot) {
        Remove-Item -LiteralPath $installRoot -Recurse -Force
    }
    Copy-Item -LiteralPath $sourceRoot -Destination $installRoot -Recurse -Force

    $launcher = Join-Path $installRoot "bin\maestro.bat"
    if (-not (Test-Path $launcher)) {
        $launcher = Join-Path $installRoot "bin\maestro"
    }
    if (-not (Test-Path $launcher)) {
        throw "Maestro installation completed without a usable launcher."
    }

    if (-not [Runtime.InteropServices.RuntimeInformation]::IsOSPlatform(
            [Runtime.InteropServices.OSPlatform]::Windows)) {
        & chmod +x $launcher
        if ($LASTEXITCODE -ne 0) {
            throw "Unable to mark the Maestro launcher executable."
        }
    }

    & $launcher --version
    if ($LASTEXITCODE -ne 0) {
        throw "Maestro installation failed its version check."
    }
}
finally {
    if (Test-Path $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force
    }
}
