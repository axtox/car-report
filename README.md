# Car Report

---

**Not maintained:** Car Report has been a project I created and maintained in my free time. I realized that I don't enjoy maintaining it anymore and so I decided to archive it. The app is now unpublished on Google Play. Feel free to keep using the app as long as it works. I hope it has been useful to you. :-)

---

> Android app for saving and looking up costs (refuelings, ...) of your car.

Car Report is an android app, which lets you enter refuelings and other income and expenses of your
cars and displays nice reports. The following are currently included:

1. Fuel consumption
1. Fuel price
1. Mileage
1. Costs in general

You can add reminders based on mileage and time for car related recurring actions, e.g. general
inspection once a year.

It provides synchronization with Dropbox and Google Drive and has basic backup/restore and CSV
import/export functionality.

## Install

[Car Report on Play Store](https://play.google.com/store/apps/details?id=me.kuehle.carreport)
_(This is the full version.)_

[Car Report on F-Droid](https://f-droid.org/repository/browse/?fdid=me.kuehle.carreport)
_(This is a special FOSS version without Google Drive sync.)_

## Run and test (Windows / PowerShell)

Open this repository in VS Code. In a terminal at the repository root, run:

```powershell
.\tools\android-harness.ps1 doctor
.\tools\android-harness.ps1 run -Flavor foss
```

If PowerShell blocks scripts, use `powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1`
instead of `.\tools\android-harness.ps1` in each command. `doctor` checks the Android CLI, JDK,
Gradle wrapper, SDK and emulator. If setup is missing, run `.\tools\android-harness.ps1 bootstrap`.
The launch command starts the `medium_phone` emulator if needed, builds, installs and opens the app.
Use `-Flavor full` to launch the version with Google Drive; `foss` omits it. Both use the same
Android package ID, so they replace each other when installed.

| What | Command |
| --- | --- |
| Unit tests (JVM, no emulator) | `.\tools\android-harness.ps1 unit` |
| Instrumented tests (emulator) | `.\tools\android-harness.ps1 device` |
| Automated UI journeys (Maestro) | `.\tools\android-harness.ps1 e2e -Flavor foss` |
| Build debug APKs | `.\tools\android-harness.ps1 build` |
| Lint | `.\tools\android-harness.ps1 lint` |

`unit`, `device`, `build` and `lint` run both flavors by default; add `-Flavor foss` or `-Flavor full`
to run only one. `e2e` also accepts both (omit `-Flavor`) or either flavor alone. `device` and `e2e`
clear app data on the emulator; `run` preserves it. The Gherkin catalog is separate from running
tests: `.\tools\android-harness.ps1 catalog`.

In VS Code, press **F5** and choose **Car Report: FOSS** or **Car Report: Full** to launch.
These configurations run the app; they do not attach an Android debugger. Open **Terminal > Run
Task** for the checks above; **Run Test Task** defaults to unit tests. Unit tests rerun on every
invocation and print color-coded `PASS`/`FAIL`/`SKIP` results plus totals per flavor in the terminal.
For toolchain details and additional commands, see [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md).

For UI tests, press **F5** and choose **Car Report: UI tests (visible)** to watch Maestro on the
emulator (an existing one is mirrored), **UI tests (headless)** to run without opening a window, or
**UI tests (parallel, headless)** to split flows across online emulators. Each asks for `foss`,
`full`, or `all`. Flavors run one at a time; parallel splits flows within each flavor. With only one
emulator, parallel mode runs sequentially and says so. Headless mode reuses an existing emulator;
it only avoids opening a window when starting a new one. To select an opened emulator explicitly,
use `.\tools\android-harness.ps1 e2e -Flavor foss -DeviceSerial emulator-5554`. UI tests clear app
data; use a disposable emulator. Visible mode closes the mirror after the tests, even if it was
already open, and stops an emulator it started. An emulator already running is left running.

Reports: unit tests are in `app/build/reports/tests/`; instrumented tests are in
`app/build/reports/androidTests/connected/flavors/`; Maestro writes
`build/maestro/<flavor>/report.xml`.

For release APKs, run `.\gradlew.bat assembleFullRelease` or `.\gradlew.bat assembleFossRelease`
with your own signing configuration.

## Copilot entry agents

Choose one of two agents in the VS Code agent picker:

- **Car Report Legacy** — cover and preserve current behavior before replacement.
- **Car Report Feature** — refine an idea, create ready tasks, and deliver it with TDD.

The planner, test, modernization, and review specialists are internal sub-agents. The selected
entry agent routes to them automatically.

## Regression testing

Current behavior is cataloged as portable Gherkin in [qa/features](qa/features/). The test pyramid,
TestOps traceability, Maestro journeys, GitHub Actions jobs, and TDD rules are documented in
[docs/TEST-STRATEGY.md](docs/TEST-STRATEGY.md). Model and token-efficient agent routing is defined in
[docs/AGENT-ROUTING.md](docs/AGENT-ROUTING.md).
Domain terminology is maintained in [docs/DOMAIN-GLOSSARY.md](docs/DOMAIN-GLOSSARY.md), and
accepted architecture decisions are stored as ADRs under [docs/adrs](docs/adrs/README.md);
competing proposal paths are RFCs under [docs/rfcs](docs/rfcs/README.md).

**Note:** It seems gradle will try to download the Google Play Services libraries in a FOSS build,
although they are not used for compiling. If you don't have these libraries available, you need
to temporary remove all lines prefixed with `fullCompile` from the _build.gradle_ file in the
app folder. See [this comment](https://bitbucket.org/frigus02/car-report/issues/53/dependence-on-proprietary-components#comment-21959839)
for more information.

## License

[Apache 2.0 © Jan Kühle.](../COPYING)
