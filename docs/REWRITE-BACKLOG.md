# Rewrite backlog

This is the dependency-ordered backlog for the selected full, behavior-preserving rewrite. Individual
items must still meet the ready criteria in [TASK-TEMPLATE.md](TASK-TEMPLATE.md).

## 0. Characterization gate

The canonical 80-scenario inventory is [qa/features](../qa/features/) and its automated
traceability is `qa/traceability.json`. No production rewrite item can leave this gate until its
affected `@P0` and `@P1` scenarios are automated.

1. [x] Replace the retired JCenter-only color picker without behavior drift.
2. [ ] Add fast local tests for calculator, recurrence, balancing, and report calculations.
   The recurrence suite is complete and now runs on the JVM in both flavors.
3. Add CSV round-trip and malformed/legacy import fixtures.
4. Snapshot database schemas and representative v2-v11 migration fixtures.
5. Confirm expected behavior for both flavors on the API 36 emulator.
6. Run the Maestro smoke journey on API 34 and promote it from non-gating infrastructure check.

## 1. Build and application foundation

1. Migrate to AGP 9/Gradle 9/Kotlin DSL and a version catalog.
2. Decide and record `minSdk`; satisfy API 36 behavior and permissions without compatibility gaps.
3. Add Kotlin, Compose Material 3, Hilt, Room/KSP, local test, instrumentation, lint, and release
   gates.
4. Add a single Compose activity and typed Navigation 3 shell while preserving the legacy entry
   points behind feature switches.

## 2. Domain and data

1. Port pure value logic and entities into Kotlin domain code.
2. Replace generated cursor access with repository contracts and Room DAOs.
3. Implement all migrations and CRUD/transaction tests.
4. Replace Android preferences with DataStore and a one-time migration.

## 3. Core features

1. Cars and fuel types.
2. Refuelings and partial/balanced refueling behavior.
3. Other costs.
4. Reminders.
5. Reports, calculator, and charts.

Each feature is done only when it reaches behavior parity, accessibility, localization, state
restoration, and emulator coverage.

## 4. Files, backup, and synchronization

1. Backup/restore and scoped-storage access.
2. CSV import/export compatibility.
3. WebDAV and Dropbox providers.
4. Full-only Google Drive provider and flavor isolation.
5. Replace legacy account/sync adapters with explicit WorkManager jobs and typed errors.

## 5. Release gate

1. Notification, boot, background-work, permission, deep-link, and exported-component review.
2. Database and backup restore tests on upgrades from representative old versions.
3. Performance startup/list/navigation checks on the API 36 emulator.
4. R8, APK/AAB size, FOSS dependency, privacy, signing, and release verification.
5. Remove legacy Java/XML/UI/provider code only after the replacement and rollback criteria pass.

## Agent routing for every item

Run `tools\route-android-task.ps1` when creating the task. Use the economy test engineer for routine
fixtures, the balanced test architect for P0 migration/sync/security characterization, and the deep
reviewer before changing user data, compatibility, permissions, or release behavior.
