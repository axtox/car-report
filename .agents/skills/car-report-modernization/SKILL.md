---
name: car-report-modernization
description: Use when planning or implementing the Car Report legacy-Java-to-Kotlin full rewrite, selecting reusable logic, changing persistence, UI, synchronization, reminders, backup, or product flavors.
---

# Car Report modernization

## Non-negotiable contracts

- Preserve behavior from the legacy implementation before replacing it.
- Preserve `foss` and `full`; Google Drive stays in `full`.
- Preserve every database upgrade and never enable destructive Room migration fallback.
- Preserve CSV/backup formats, calculations, recurrence semantics, reports, reminders, translations,
  and synchronization outcomes.
- Keep generated ContentProvider/cursor code as a compatibility reference, not as the target domain
  API.

## Reuse map

- Calculation/report/balancing behavior: `app/src/main/java/me/kuehle/carreport/data`.
- Calculator, recurrence, and time-span behavior: `app/src/main/java/me/kuehle/carreport/util`.
- Database and historical migrations: `model/CarReportDatabase.java` and
  `app/src/main/assets/migrations`.
- CSV/backup contract: `util/backup/CSVExportImport.java` and `CSVConvert.java`.
- Sync contract: `util/sync/AbstractSyncProvider.java` and flavor-specific providers.
- Reminder behavior: `util/reminder/ReminderService.java`.

## Target shape

Use one Kotlin app module until a real boundary justifies another module:

- Pure domain values, use cases, calculations, and repository interfaces.
- Room/DataStore/CSV/backup/sync implementations in data adapters.
- Hilt composition at the application edge.
- ViewModels exposing immutable UI state through coroutines/Flow.
- Compose Material 3 screens and Navigation 3 destinations.
- WorkManager for backup, sync, and deferrable reminder work.
- Platform adapters for notifications, files, accounts, clock, and browser flow.

## Migration discipline

Load the matching first-party skill for AGP 9, Compose XML migration, Navigation 3, testing,
performance, permissions, or intents. Characterize the old slice, port the boundary behind an
interface, wire the new implementation, verify both flavors, and only then remove legacy code.
