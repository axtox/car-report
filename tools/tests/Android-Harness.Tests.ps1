Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

. (Join-Path $PSScriptRoot "..\android-harness.ps1")

$knownWarning = "cvc-complex-type.2.4.a: Invalid content was found starting with element 'base-extension'. One of '{layoutlib}' is expected.:"
$knownException = "org.xml.sax.SAXParseException; lineNumber: 153; columnNumber: 23; $knownWarning"
$unexpected = 'unexpected element (uri:"", local:"abis"). Expected elements are <{}vendor>,<{}codename>,<{}abi>,<{}api-level>,<{}tag>'
$limit = "Errors limit exceeded. To receive all errors set com.sun.xml.bind logger to FINEST level."
$mapping = "Mapping new ns http://schemas.android.com/repository/android/common/02 to old ns http://schemas.android.com/repository/android/common/01"
$summary = "Legacy Android SDK metadata warnings omitted (optional platform/emulator fields); other warnings and test failures remain visible."

$output = @(
    "BUILD STARTED"
    $mapping
    $knownWarning
    $knownException
    "    at com.sun.org.apache.xerces.internal.util.ErrorHandlerWrapper.error(ErrorHandlerWrapper.java:135)"
    "    at javax.xml.bind.helpers.AbstractUnmarshallerImpl.unmarshal(AbstractUnmarshallerImpl.java:140)"
    "    at org.gradle.tooling.internal.provider.SessionFailureReportingActionExecuter.execute(SessionFailureReportingActionExecuter.java:59)"
    "    ... 12 more"
    $unexpected
    $limit
    "BUILD SUCCESSFUL"
) | Convert-GradleOutput
if (($output -join '|') -ne ("BUILD STARTED|$summary|BUILD SUCCESSFUL")) {
    throw "Known SDK warnings were not filtered: $($output -join '|')"
}

$output = @(
    $limit
    "warning: real compiler warning"
    "cvc-complex-type.2.4.a: Invalid content was found starting with element 'different'."
    "org.xml.sax.SAXParseException; lineNumber: 1; columnNumber: 2; unrelated"
    "    at example.RealFailure.run(RealFailure.java:1)"
    $knownWarning
    "    at com.sun.org.apache.xerces.internal.util.ErrorHandlerWrapper.error(ErrorHandlerWrapper.java:135)"
    "FAILURE: 1 test failed"
    "    at example.Test.run(Test.java:12)"
) | Convert-GradleOutput
if (($output -join '|') -ne ($limit + "|warning: real compiler warning|cvc-complex-type.2.4.a: Invalid content was found starting with element 'different'.|org.xml.sax.SAXParseException; lineNumber: 1; columnNumber: 2; unrelated|    at example.RealFailure.run(RealFailure.java:1)|$summary|FAILURE: 1 test failed|    at example.Test.run(Test.java:12)")) {
    throw "Unrelated warnings or failures were filtered: $($output -join '|')"
}

$failed = $false
try {
    Invoke-Native -FilePath (Get-PowerShell) -ArgumentList @("-NoProfile", "-Command", "exit 7") `
        -Description "Intentional failure" -FilterSdkMetadataWarnings
} catch {
    $failed = $_.Exception.Message -like "*failed with exit code 7*"
}
if (-not $failed) {
    throw "The filtered native command did not preserve its exit code."
}

$result = Format-GradleTestLine -Line "me.kuehle.carreport.util.RecurrencesTest > testDefault PASSED"
if ($result.Text -ne "  PASS  RecurrencesTest > testDefault" -or $result.Color -ne "Green") {
    throw "Passing tests must be easy to read and green."
}
$result = Format-GradleTestLine -Line "me.kuehle.carreport.util.RecurrencesTest > testBroken FAILED"
if ($result.Text -ne "  FAIL  RecurrencesTest > testBroken" -or $result.Color -ne "Red") {
    throw "Failed tests must remain visible and red."
}
$result = Format-GradleTestLine -Line "me.kuehle.carreport.util.RecurrencesTest > testSkipped SKIPPED"
if ($result.Text -ne "  SKIP  RecurrencesTest > testSkipped" -or $result.Color -ne "Yellow") {
    throw "Skipped tests must remain visible and yellow."
}
$result = Format-GradleTestLine -Line ":app:testFossDebugUnitTest: SUCCESS - 6 tests, 6 passed, 0 failed, 0 skipped"
if ($result.Text -ne "FOSS: PASS - 6 tests, 6 passed, 0 failed, 0 skipped" -or $result.Color -ne "Green") {
    throw "Flavor summaries must be readable and green on success."
}
$result = Format-GradleTestLine -Line ":app:testFullDebugUnitTest: FAILURE - 6 tests, 5 passed, 1 failed, 0 skipped"
if ($result.Text -ne "FULL: FAIL - 6 tests, 5 passed, 1 failed, 0 skipped" -or $result.Color -ne "Red") {
    throw "Flavor summaries must remain red on failure."
}
$result = Format-GradleTestLine -Line "> Task :app:testFullDebugUnitTest" -Compact
if ($result.Text -ne "FULL unit tests" -or $result.Color -ne "Cyan") {
    throw "Flavor headers must be readable."
}
$result = Format-GradleTestLine -Line "> Task :app:compileFullDebugJavaWithJavac UP-TO-DATE" -Compact
if (-not $result.Hidden) {
    throw "Routine Gradle task lines should not bury unit test results."
}
$result = Format-GradleTestLine -Line "warning: real compiler warning" -Compact
if ($result.Hidden -or $result.Text -ne "warning: real compiler warning") {
    throw "Compact output must retain real warnings."
}
$result = Format-GradleTestLine -Line "FAILURE: Build failed with an exception." -Compact
if ($result.Text -ne "FAILURE: Build failed with an exception." -or $result.Color -ne "Red") {
    throw "Gradle failure headings must remain visible and red."
}

$serials = @(Get-EmulatorSerials -Devices @("List of devices attached", "emulator-5554 device", "emulator-5556 device product:test", "physical-123 device", "emulator-5558 offline"))
if (($serials -join ',') -ne 'emulator-5554,emulator-5556') {
    throw "Only online emulators may be selected for UI tests."
}
$serials = @(Select-UiTestSerials -Serials @("emulator-5554", "emulator-5556", "emulator-5558") -Parallel -FlowCount 2)
if (($serials -join ',') -ne 'emulator-5554,emulator-5556') {
    throw "Parallel UI tests must cap shards at the number of flows."
}
$serials = @(Select-UiTestSerials -Serials @("emulator-5554", "emulator-5556") -DeviceSerial "emulator-5556")
if (($serials -join ',') -ne 'emulator-5556') {
    throw "Visible UI tests must target the requested emulator."
}
$arguments = @(Get-MaestroDeviceArguments -Serials @("emulator-5554", "emulator-5556") -Parallel)
if (($arguments -join '|') -ne '--device|emulator-5554,emulator-5556|--shard-split|2') {
    throw "Parallel Maestro must explicitly target and split across the selected emulators."
}
$arguments = @(Get-MaestroDeviceArguments -Serials @("emulator-5554") -Parallel)
if (($arguments -join '|') -ne '--device|emulator-5554') {
    throw "A single emulator must run sequentially without Maestro sharding."
}
$mirrors = @(
    [pscustomobject]@{ ProcessId = 10; CommandLine = "android_device_hub.exe --device emulator-5554 --codec avc" }
    [pscustomobject]@{ ProcessId = 11; CommandLine = "android_device_hub.exe --type=renderer --device emulator-5554" }
    [pscustomobject]@{ ProcessId = 12; CommandLine = "android_device_hub.exe --device emulator-5556" }
)
if ((Get-EmulatorMirrorProcessIds -Serial "emulator-5554" -Processes $mirrors) -ne 10) {
    throw "Cleanup must identify only the main mirror process for the selected emulator."
}
$launch = (Get-Content -Raw (Join-Path $repoRoot ".vscode\launch.json") | ConvertFrom-Json).configurations
foreach ($name in @("Car Report: UI tests (visible)", "Car Report: UI tests (headless)", "Car Report: UI tests (parallel, headless)")) {
    $config = $launch | Where-Object { $_.name -eq $name }
    if (-not $config -or $config.command -notmatch 'e2e' -or $config.command -notmatch '\$\{input:uiTestFlavor\}') {
        throw "Missing flavor-aware UI launch: $name"
    }
    if ($name -like '*visible*' -and $config.command -notmatch '-ShowEmulator') {
        throw "Visible UI launch must show the selected emulator."
    }
    if ($config.autoAttachChildProcesses -ne $false) {
        throw "UI launches must not attach the JavaScript debugger to the emulator mirror."
    }
    if ($name -like '*headless*' -and $config.command -notmatch '-Headless') {
        throw "Headless UI launch must start hidden when needed."
    }
    if ($name -like '*parallel*' -and $config.command -notmatch '-Parallel') {
        throw "Parallel UI launch must enable Maestro sharding."
    }
}

Write-Output "Android harness output tests passed."
