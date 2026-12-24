[CmdletBinding()]
param(
    [string]$AdbPath = "adb",
    [string]$Serial,
    [switch]$ClearData,
    [switch]$ConfigureInputMethod,
    [switch]$ValidateConfigurationOnly
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$environmentPath = Join-Path (Join-Path $repoRoot ".github") "android-test-environment.json"
$environment = Get-Content -Raw $environmentPath | ConvertFrom-Json

function Assert-Configuration {
    if ([int]$environment.emulator.apiLevel -le 0) {
        throw "The emulator API level must be a positive number."
    }
    if (-not [string]$environment.emulator.profile) {
        throw "The emulator profile is required."
    }
    if (-not [string]$environment.emulator.abi) {
        throw "The emulator ABI is required."
    }
    if (-not [string]$environment.inputMethod.defaultIme) {
        throw "The default input method is required."
    }
    if ([bool]$environment.inputMethod.stylusInput) {
        throw "Stylus input is not allowed in the deterministic Android test environment."
    }
    if (-not [string]$environment.app.packageId) {
        throw "The application package ID is required."
    }
}

function Get-AdbExecutable {
    if ((Test-Path $AdbPath) -or (Get-Command $AdbPath -ErrorAction SilentlyContinue)) {
        return $AdbPath
    }
    $candidate = Join-Path $env:LOCALAPPDATA "Android\Sdk\platform-tools\adb.exe"
    if (Test-Path $candidate) {
        return $candidate
    }
    throw "adb was not found. Pass -AdbPath or add adb to PATH."
}

function Invoke-AdbOutput {
    param([Parameter(Mandatory = $true)][string[]]$Arguments)
    $output = & $script:adb @Arguments 2>&1
    if ($LASTEXITCODE -ne 0) {
        throw "adb $($Arguments -join ' ') failed: $($output -join [Environment]::NewLine)"
    }
    return @($output | ForEach-Object { $_.ToString().Trim() } | Where-Object { $_ })
}

Assert-Configuration
if ($ValidateConfigurationOnly) {
    Write-Output "Android test environment configuration is valid."
    return
}

$script:adb = Get-AdbExecutable
if (-not $Serial) {
    $devices = Invoke-AdbOutput -Arguments @("devices")
    $emulators = @($devices | Where-Object { $_ -match "^(emulator-\d+)\s+device$" })
    if ($emulators.Count -ne 1) {
        throw "Expected exactly one online emulator; found $($emulators.Count). Pass -Serial explicitly."
    }
    $Serial = ($emulators[0] -split "\s+")[0]
}

$deviceArguments = @("-s", $Serial)
Invoke-AdbOutput -Arguments ($deviceArguments + @("wait-for-device")) | Out-Null

$bootCompleted = ""
$deadline = (Get-Date).AddMinutes(2)
while ((Get-Date) -lt $deadline) {
    $bootCompleted = (Invoke-AdbOutput -Arguments (
        $deviceArguments + @("shell", "getprop", "sys.boot_completed")
    ) | Select-Object -Last 1)
    if ($bootCompleted -eq "1") {
        break
    }
    Start-Sleep -Seconds 2
}
if ($bootCompleted -ne "1") {
    throw "Emulator $Serial did not finish booting."
}

$actual = [ordered]@{
    apiLevel = [int]((Invoke-AdbOutput -Arguments (
        $deviceArguments + @("shell", "getprop", "ro.build.version.sdk")
    ) | Select-Object -Last 1))
    abi = (Invoke-AdbOutput -Arguments (
        $deviceArguments + @("shell", "getprop", "ro.product.cpu.abi")
    ) | Select-Object -Last 1)
    size = (Invoke-AdbOutput -Arguments ($deviceArguments + @("shell", "wm", "size")) | Select-Object -Last 1)
    density = (Invoke-AdbOutput -Arguments ($deviceArguments + @("shell", "wm", "density")) | Select-Object -Last 1)
    timeZone = (Invoke-AdbOutput -Arguments (
        $deviceArguments + @("shell", "getprop", "persist.sys.timezone")
    ) | Select-Object -Last 1)
}

if ($actual.apiLevel -ne [int]$environment.emulator.apiLevel) {
    throw "Emulator API is $($actual.apiLevel); expected $($environment.emulator.apiLevel)."
}
if ($actual.abi -ne [string]$environment.emulator.abi) {
    throw "Emulator ABI is $($actual.abi); expected $($environment.emulator.abi)."
}
$expectedSize = "Physical size: $($environment.emulator.width)x$($environment.emulator.height)"
if ($actual.size -ne $expectedSize) {
    throw "Emulator size is '$($actual.size)'; expected '$expectedSize'."
}
$expectedDensity = "Physical density: $($environment.emulator.density)"
if ($actual.density -ne $expectedDensity) {
    throw "Emulator density is '$($actual.density)'; expected '$expectedDensity'."
}

$settings = @(
    ,@("global", "window_animation_scale", "0")
    ,@("global", "transition_animation_scale", "0")
    ,@("global", "animator_duration_scale", "0")
    ,@("system", "accelerometer_rotation", "0")
    ,@("system", "user_rotation", "0")
)
foreach ($setting in $settings) {
    Invoke-AdbOutput -Arguments (
        $deviceArguments + @("shell", "settings", "put", $setting[0], $setting[1], $setting[2])
    ) | Out-Null
}

$ime = [string]$environment.inputMethod.defaultIme
if ($ConfigureInputMethod) {
    Invoke-AdbOutput -Arguments (
        $deviceArguments + @("shell", "settings", "put", "secure",
            "show_ime_with_hard_keyboard", "0")
    ) | Out-Null
    $enabledImes = @(Invoke-AdbOutput -Arguments ($deviceArguments + @("shell", "ime", "list", "-s")))
    if ($enabledImes -notcontains $ime) {
        Invoke-AdbOutput -Arguments ($deviceArguments + @("shell", "ime", "enable", $ime)) | Out-Null
    }
    $allImes = @(Invoke-AdbOutput -Arguments ($deviceArguments + @("shell", "ime", "list", "-a", "-s")))
    foreach ($stylusIme in @($allImes | Where-Object { $_ -match "stylus|handwriting" })) {
        Invoke-AdbOutput -Arguments ($deviceArguments + @("shell", "ime", "disable", $stylusIme)) | Out-Null
    }
    Invoke-AdbOutput -Arguments ($deviceArguments + @("shell", "ime", "set", $ime)) | Out-Null
}
$activeIme = (Invoke-AdbOutput -Arguments (
    $deviceArguments + @("shell", "settings", "get", "secure", "default_input_method")
) | Select-Object -Last 1)
if ($activeIme -ne $ime) {
    $guidance = if ($ConfigureInputMethod) {
        "Configuration did not persist."
    } else {
        "Run android-harness.ps1 configure-device once for this emulator."
    }
    throw "Active IME is '$activeIme'; expected '$ime'. $guidance"
}
$showImeWithHardKeyboard = (Invoke-AdbOutput -Arguments (
    $deviceArguments + @("shell", "settings", "get", "secure", "show_ime_with_hard_keyboard")
) | Select-Object -Last 1)
if ($showImeWithHardKeyboard -ne "0") {
    $guidance = if ($ConfigureInputMethod) {
        "Configuration did not persist."
    } else {
        "Run android-harness.ps1 configure-device once for this emulator."
    }
    throw "Soft IME is configured for a hard keyboard. $guidance"
}

$packageId = [string]$environment.app.packageId
$packagePath = & $script:adb @deviceArguments shell pm path $packageId 2>$null
if ($LASTEXITCODE -eq 0 -and $packagePath) {
    if ($ClearData) {
        Invoke-AdbOutput -Arguments ($deviceArguments + @("shell", "pm", "clear", $packageId)) | Out-Null
    }
    Invoke-AdbOutput -Arguments (
        $deviceArguments + @("shell", "cmd", "locale", "set-app-locales", $packageId,
            "--locales", [string]$environment.emulator.locale)
    ) | Out-Null
}

$report = [pscustomobject][ordered]@{
    serial = $Serial
    apiLevel = $actual.apiLevel
    abi = $actual.abi
    size = $actual.size
    density = $actual.density
    timeZone = $actual.timeZone
    locale = [string]$environment.emulator.locale
    inputMethod = $activeIme
    inputMethodConfigured = [bool]$ConfigureInputMethod
    showImeWithHardKeyboard = $showImeWithHardKeyboard
    clearState = [bool]$ClearData
}
$reportDirectory = Join-Path (Join-Path $repoRoot "build") "reports"
New-Item -ItemType Directory -Path $reportDirectory -Force | Out-Null
$reportPath = Join-Path $reportDirectory "android-test-environment.json"
$report | ConvertTo-Json -Depth 3 | Set-Content -Encoding UTF8 $reportPath

Write-Output "Android test device prepared: $Serial, API $($actual.apiLevel), $($actual.abi), $activeIme."
