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

## Build

The project is being upgraded from a legacy Java/XML codebase to Kotlin and Jetpack Compose.
Use the checked-in harness so Java, Gradle, Android SDK, skills, and emulator commands remain
consistent. See [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) and [AGENTS.md](AGENTS.md).

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 doctor
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 build -Flavor foss
powershell -ExecutionPolicy Bypass -File .\tools\android-harness.ps1 run -Flavor foss
```

For direct legacy Gradle use, run the wrapper from the repository root.

```
# Full version
.\gradlew.bat assembleFullRelease

# FOSS version
.\gradlew.bat assembleFossRelease
```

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
