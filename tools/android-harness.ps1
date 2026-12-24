[CmdletBinding()]
param(
    [ValidateSet("doctor", "bootstrap", "refresh", "catalog", "architecture", "rfc", "adr", "route", "build", "unit", "lint", "device", "emulator", "configure-device", "prepare-device", "e2e", "run")]
    [string]$Action = "doctor",

    [ValidateSet("all", "foss", "full")]
    [string]$Flavor = "all",

    [string]$AvdName = "medium_phone",

    [switch]$Headless,

    [string]$Task,

    [switch]$ReleaseCatalog,

    [string]$MaestroTags = "smoke"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$gradleWrapper = Join-Path $repoRoot "gradlew.bat"

function Invoke-Native {
    param(
        [Parameter(Mandatory = $true)]
        [string]$FilePath,

        [string[]]$ArgumentList = @(),

        [Parameter(Mandatory = $true)]
        [string]$Description
    )

    Write-Host ""
    Write-Host "==> $Description"
    & $FilePath @ArgumentList
    if ($LASTEXITCODE -ne 0) {
        throw "$Description failed with exit code $LASTEXITCODE."
    }
}

function Get-PowerShell {
    $powershell = Join-Path $PSHOME "powershell.exe"
    if (Test-Path $powershell) {
        return $powershell
    }

    $pwsh = Get-Command "pwsh" -ErrorAction SilentlyContinue
    if ($pwsh) {
        return $pwsh.Source
    }
    throw "PowerShell executable was not found."
}

function Invoke-RepositoryScript {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RelativePath,

        [string[]]$ArgumentList = @()
    )
    Invoke-Native -FilePath (Get-PowerShell) `
        -ArgumentList (@("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", (Join-Path $repoRoot $RelativePath)) + $ArgumentList) `
        -Description "PowerShell $RelativePath"
}

function Get-AndroidCli {
    $command = Get-Command "android" -ErrorAction SilentlyContinue
    if ($command) {
        return $command.Source
    }

    $path = Join-Path $env:USERPROFILE ".android\bin\android-cli.exe"
    if (Test-Path $path) {
        return $path
    }

    throw "Android CLI was not found. Install it from https://developer.android.com/tools/agents/android-cli/download."
}

function Get-AndroidSdk {
    $candidates = @(
        $env:ANDROID_HOME
        $env:ANDROID_SDK_ROOT
        (Join-Path $env:LOCALAPPDATA "Android\Sdk")
    ) | Where-Object { $_ }

    foreach ($candidate in $candidates | Select-Object -Unique) {
        if (Test-Path $candidate) {
            return (Resolve-Path $candidate).Path
        }
    }

    if ($Action -eq "bootstrap") {
        $defaultPath = Join-Path $env:LOCALAPPDATA "Android\Sdk"
        New-Item -ItemType Directory -Path $defaultPath -Force | Out-Null
        return $defaultPath
    }

    throw "Android SDK was not found. Run this harness with the 'bootstrap' action."
}

function Get-WrapperJavaMajor {
    $properties = Get-Content (Join-Path $repoRoot "gradle\wrapper\gradle-wrapper.properties")
    $distribution = $properties | Where-Object { $_ -like "distributionUrl=*" }
    if ($distribution -match "gradle-4\.") {
        return 8
    }
    return 17
}

function Get-JavaHome {
    $major = Get-WrapperJavaMajor
    if ($env:JAVA_HOME -and (Test-Path (Join-Path $env:JAVA_HOME "bin\java.exe"))) {
        $previousErrorAction = $ErrorActionPreference
        $ErrorActionPreference = "Continue"
        try {
            $candidateVersion = & (Join-Path $env:JAVA_HOME "bin\java.exe") -version 2>&1
        }
        finally {
            $ErrorActionPreference = $previousErrorAction
        }
        $versionLine = $candidateVersion | Select-Object -First 1
        if ($versionLine -match 'version "(1\.)?(\d+)') {
            $candidateMajor = [int]$Matches[2]
            if ($candidateMajor -eq $major) {
                return $env:JAVA_HOME
            }
        }
    }

    $adoptiumRoot = "C:\Program Files\Eclipse Adoptium"
    if (Test-Path $adoptiumRoot) {
        $match = Get-ChildItem $adoptiumRoot -Directory |
            Where-Object { $_.Name -like "jdk-$major*" } |
            Sort-Object Name -Descending |
            Select-Object -First 1
        if ($match) {
            return $match.FullName
        }
    }

    $studioJbr = "C:\Program Files\Android\Android Studio\jbr"
    if (Test-Path (Join-Path $studioJbr "bin\java.exe")) {
        return $studioJbr
    }

    throw "No compatible JDK was found. Install Temurin JDK $major or set JAVA_HOME."
}

function Get-Java17Home {
    $adoptiumRoot = "C:\Program Files\Eclipse Adoptium"
    if (Test-Path $adoptiumRoot) {
        $match = Get-ChildItem $adoptiumRoot -Directory |
            Where-Object { $_.Name -like "jdk-17*" } |
            Sort-Object Name -Descending |
            Select-Object -First 1
        if ($match) {
            return $match.FullName
        }
    }

    $studioJbr = "C:\Program Files\Android\Android Studio\jbr"
    if (Test-Path (Join-Path $studioJbr "bin\java.exe")) {
        return $studioJbr
    }
    throw "JDK 17 was not found. Install Temurin JDK 17 for Maestro."
}

function Initialize-AndroidEnvironment {
    $script:androidCli = Get-AndroidCli
    $script:androidSdk = Get-AndroidSdk
    $script:javaHome = Get-JavaHome
    $script:adb = Join-Path $script:androidSdk "platform-tools\adb.exe"

    if (-not (Test-Path $gradleWrapper)) {
        throw "Gradle wrapper was not found at $gradleWrapper."
    }
    if ($Action -ne "bootstrap" -and -not (Test-Path $script:adb)) {
        throw "adb was not found. Run the 'bootstrap' action."
    }

    $env:JAVA_HOME = $script:javaHome
    $env:ANDROID_HOME = $script:androidSdk
    $env:ANDROID_SDK_ROOT = $script:androidSdk
    $env:Path = "$(Join-Path $script:javaHome 'bin');$(Join-Path $script:androidSdk 'platform-tools');$(Join-Path $script:androidSdk 'emulator');$env:Path"
}

function Get-Flavors {
    if ($Flavor -eq "all") {
        return @("foss", "full")
    }
    return @($Flavor)
}

function Get-CapitalizedFlavor {
    param([Parameter(Mandatory = $true)][string]$Name)
    return (Get-Culture).TextInfo.ToTitleCase($Name)
}

function Invoke-Gradle {
    param([Parameter(Mandatory = $true)][string[]]$Tasks)
    $testEnvironment = Get-Content -Raw (Join-Path (Join-Path $repoRoot ".github") "android-test-environment.json") |
        ConvertFrom-Json
    $arguments = @("-Duser.timezone=$($testEnvironment.host.timeZone)") + $Tasks + @("--no-daemon")
    $previousJavaToolOptions = $env:JAVA_TOOL_OPTIONS
    try {
        $javaToolOptions = @(
            $previousJavaToolOptions,
            "-Duser.timezone=$($testEnvironment.host.timeZone)"
        ) | Where-Object { $_ } | ForEach-Object { $_ } | Select-Object -Unique
        $env:JAVA_TOOL_OPTIONS = $javaToolOptions -join " "
        Invoke-Native -FilePath $gradleWrapper -ArgumentList $arguments `
            -Description "Gradle $($Tasks -join ' ')"
    }
    finally {
        $env:JAVA_TOOL_OPTIONS = $previousJavaToolOptions
    }
}

function Get-OnlineEmulator {
    $devices = & $script:adb devices
    if ($LASTEXITCODE -ne 0) {
        throw "Unable to query adb devices."
    }
    $match = $devices | Select-String -Pattern "^(emulator-\d+)\s+device$" | Select-Object -First 1
    if ($match) {
        return $match.Matches[0].Groups[1].Value
    }
    return $null
}

function Wait-ForEmulatorBoot {
    $deadline = (Get-Date).AddMinutes(4)
    while ((Get-Date) -lt $deadline) {
        $serial = Get-OnlineEmulator
        if ($serial) {
            $bootCompleted = & $script:adb -s $serial shell getprop sys.boot_completed 2>$null
            if ($LASTEXITCODE -eq 0 -and $bootCompleted.Trim() -eq "1") {
                Write-Host "Emulator $serial is online and booted."
                return
            }
        }
        Start-Sleep -Seconds 5
    }

    throw "Emulator $AvdName did not finish booting. Inspect $env:USERPROFILE\.android\$AvdName\emulator.log."
}

function Start-Emulator {
    if (Get-OnlineEmulator) {
        Write-Host "An emulator is already online."
        return
    }

    $testEnvironment = Get-Content -Raw (Join-Path (Join-Path $repoRoot ".github") "android-test-environment.json") |
        ConvertFrom-Json
    $emulatorExecutable = Join-Path $script:androidSdk "emulator\emulator.exe"
    $arguments = @(
        "-avd", $AvdName,
        "-timezone", [string]$testEnvironment.emulator.timeZone,
        "-no-snapshot-load",
        "-no-snapshot-save"
    )
    if ($Headless) {
        $arguments += "-no-window"
    }

    Write-Host ""
    Write-Host "==> Starting emulator $AvdName"
    if ($Headless) {
        $process = Start-Process -FilePath $emulatorExecutable -ArgumentList $arguments `
            -WindowStyle Hidden -PassThru
    } else {
        $process = Start-Process -FilePath $emulatorExecutable -ArgumentList $arguments -PassThru
    }
    Start-Sleep -Seconds 2
    if ($process.HasExited) {
        throw "Unable to start emulator $AvdName."
    }
    Wait-ForEmulatorBoot
}

function Prepare-TestDevice {
    param(
        [switch]$ClearData,
        [switch]$ConfigureInputMethod
    )
    $serial = Get-OnlineEmulator
    if (-not $serial) {
        throw "No online emulator is available for test preparation."
    }
    $arguments = @(
        "-AdbPath", $script:adb,
        "-Serial", $serial
    )
    if ($ClearData) {
        $arguments += "-ClearData"
    }
    if ($ConfigureInputMethod) {
        $arguments += "-ConfigureInputMethod"
    }
    Invoke-RepositoryScript -RelativePath "tools\prepare-android-test-device.ps1" `
        -ArgumentList $arguments
}

function Get-Maestro {
    $candidates = @(
        (Join-Path $env:USERPROFILE ".maestro\bin\maestro.bat")
        (Join-Path $env:USERPROFILE ".maestro\bin\maestro")
    )
    foreach ($candidate in $candidates) {
        if (Test-Path $candidate) {
            return $candidate
        }
    }

    Invoke-RepositoryScript -RelativePath "tools\install-maestro.ps1"
    foreach ($candidate in $candidates) {
        if (Test-Path $candidate) {
            return $candidate
        }
    }
    throw "Maestro was installed without a usable launcher."
}

function Invoke-Maestro {
    param([Parameter(Mandatory = $true)][string]$CurrentFlavor)

    $maestro = Get-Maestro
    $java17 = Get-Java17Home
    $outputRoot = Join-Path $repoRoot "build\maestro\$CurrentFlavor"
    New-Item -ItemType Directory -Path $outputRoot -Force | Out-Null
    $previousJavaHome = $env:JAVA_HOME
    $previousPath = $env:Path
    try {
        $env:JAVA_HOME = $java17
        $env:Path = "$(Join-Path $java17 'bin');$env:Path"
        $env:MAESTRO_CLI_NO_ANALYTICS = "1"
        $env:MAESTRO_CLI_ANALYSIS_NOTIFICATION_DISABLED = "true"
        foreach ($flow in Get-ChildItem (Join-Path $repoRoot ".maestro\flows") -Recurse -Filter "*.yaml") {
            Invoke-Native -FilePath $maestro `
                -ArgumentList @("check-syntax", $flow.FullName) `
                -Description "Validating Maestro flow $($flow.Name)"
        }
        Invoke-Native -FilePath $maestro -ArgumentList @(
            "test",
            "--no-ansi",
            "--platform", "android",
            "--include-tags", $MaestroTags,
            "--format", "JUNIT",
            "--output", (Join-Path $outputRoot "report.xml"),
            "--test-output-dir", (Join-Path $outputRoot "artifacts"),
            "--test-suite-name", "Car Report $CurrentFlavor smoke",
            (Join-Path $repoRoot ".maestro\flows\smoke")
        ) -Description "Maestro $CurrentFlavor $MaestroTags journeys"
    }
    finally {
        $env:JAVA_HOME = $previousJavaHome
        $env:Path = $previousPath
    }
}

Push-Location $repoRoot
try {
    if ($Action -eq "route") {
        if (-not $Task) {
            throw "The route action requires -Task."
        }
        Invoke-RepositoryScript -RelativePath "tools\route-android-task.ps1" `
            -ArgumentList @("-Task", $Task)
        return
    }

    if ($Action -eq "catalog") {
        Invoke-RepositoryScript -RelativePath "tools\tests\Validate-FeatureCatalog.Tests.ps1"
        $arguments = @()
        if ($ReleaseCatalog) {
            $arguments += "-Release"
        }
        Invoke-RepositoryScript -RelativePath "tools\validate-feature-catalog.ps1" `
            -ArgumentList $arguments
        return
    }

    if ($Action -in @("architecture", "rfc", "adr")) {
        Invoke-RepositoryScript -RelativePath "tools\tests\Validate-Rfcs.Tests.ps1"
        Invoke-RepositoryScript -RelativePath "tools\validate-rfcs.ps1"
        Invoke-RepositoryScript -RelativePath "tools\tests\Validate-Adrs.Tests.ps1"
        Invoke-RepositoryScript -RelativePath "tools\validate-adrs.ps1"
        return
    }

    Initialize-AndroidEnvironment

    switch ($Action) {
        "doctor" {
            Write-Host "Repository: $repoRoot"
            Invoke-Native -FilePath $script:androidCli -ArgumentList @("--version") -Description "Android CLI"
            Invoke-Native -FilePath (Join-Path $script:javaHome "bin\java.exe") -ArgumentList @("-version") -Description "Selected JDK"
            Invoke-Native -FilePath $gradleWrapper -ArgumentList @("--version", "--no-daemon") -Description "Gradle wrapper"
            Invoke-Native -FilePath $script:adb -ArgumentList @("version") -Description "adb"
            Invoke-Native -FilePath $script:androidCli -ArgumentList @("emulator", "list") -Description "Android virtual devices"
        }
        "bootstrap" {
            Invoke-Native -FilePath $script:androidCli `
                -ArgumentList @(
                    "sdk", "install", "platform-tools", "emulator",
                    "build-tools/28.0.3", "platforms/android-28",
                    "build-tools/36.0.0", "platforms/android-36"
                ) `
                -Description "Installing Android SDK baseline"

            $avds = & $script:androidCli emulator list
            if ($LASTEXITCODE -ne 0) {
                throw "Unable to list Android virtual devices."
            }
            if (-not ($avds | Where-Object { $_.Trim() -eq $AvdName })) {
                Invoke-Native -FilePath $script:androidCli -ArgumentList @("emulator", "create", $AvdName) `
                    -Description "Creating emulator profile $AvdName"
            }
            Start-Emulator
            Prepare-TestDevice -ConfigureInputMethod
        }
        "refresh" {
            Invoke-Native -FilePath $script:androidCli -ArgumentList @("sdk", "update") -Description "Updating Android SDK"
            $officialSkills = @(
                "android-cli"
                "agp-9-upgrade"
                "migrate-xml-views-to-jetpack-compose"
                "testing-setup"
                "navigation-3"
                "jetpack-compose-performance"
                "android-intent-security"
                "android-permissions-security"
            )
            foreach ($skill in $officialSkills) {
                Invoke-Native -FilePath $script:androidCli `
                    -ArgumentList @("skills", "update", $skill, "--project", $repoRoot, "--agent", "github-copilot") `
                    -Description "Updating Android skill $skill"
            }
        }
        "build" {
            $tasks = foreach ($currentFlavor in Get-Flavors) {
                "assemble$(Get-CapitalizedFlavor $currentFlavor)Debug"
            }
            Invoke-Gradle -Tasks $tasks
        }
        "unit" {
            $tasks = foreach ($currentFlavor in Get-Flavors) {
                "test$(Get-CapitalizedFlavor $currentFlavor)DebugUnitTest"
            }
            Invoke-Gradle -Tasks $tasks
        }
        "lint" {
            $tasks = foreach ($currentFlavor in Get-Flavors) {
                "lint$(Get-CapitalizedFlavor $currentFlavor)Debug"
            }
            Invoke-Gradle -Tasks $tasks
        }
        "device" {
            Start-Emulator
            Prepare-TestDevice -ClearData
            $tasks = foreach ($currentFlavor in Get-Flavors) {
                "connected$(Get-CapitalizedFlavor $currentFlavor)DebugAndroidTest"
            }
            Invoke-Gradle -Tasks $tasks
        }
        "emulator" {
            Start-Emulator
        }
        "configure-device" {
            Start-Emulator
            Prepare-TestDevice -ConfigureInputMethod
        }
        "prepare-device" {
            Start-Emulator
            Prepare-TestDevice -ClearData
        }
        "e2e" {
            Start-Emulator
            foreach ($currentFlavor in Get-Flavors) {
                $capitalizedFlavor = Get-CapitalizedFlavor $currentFlavor
                Invoke-Gradle -Tasks @("install${capitalizedFlavor}Debug")
                Prepare-TestDevice -ClearData
                Invoke-Maestro -CurrentFlavor $currentFlavor
            }
        }
        "run" {
            if ($Flavor -eq "all") {
                throw "Select exactly one launch flavor with -Flavor foss or -Flavor full."
            }
            Start-Emulator
            $capitalizedFlavor = Get-CapitalizedFlavor $Flavor
            Invoke-Gradle -Tasks @("install${capitalizedFlavor}Debug")
            Invoke-Native -FilePath $script:adb `
                -ArgumentList @("shell", "monkey", "-p", "me.kuehle.carreport", "-c", "android.intent.category.LAUNCHER", "1") `
                -Description "Launching Car Report ($Flavor)"
        }
    }
}
finally {
    Pop-Location
}
