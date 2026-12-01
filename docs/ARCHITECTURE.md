# Architecture

## Current system

Car Report is currently a single Java Android app module. The legacy package layers are:

- `gui`: Activities, fragments, preferences, dialogs, loaders, and app navigation.
- `presentation`: small presenters for cars, fuel types, and other costs.
- `model`: Room v11 entities/DAOs plus the database singleton.
- `provider`: generated-style ContentProvider, cursors, selections, and the compatibility
  SQLite helper.
- `data`: report, calculation, query, and balancing behavior.
- `util`: recurrence, calculator, chart, backup, synchronization, reminder, and helper code.
- `src/foss` and `src/full`: flavor-specific manifests, resources, and synchronization code.

The launcher is `gui.MainActivity`. The app still mixes ContentProvider/cursor APIs, Room,
Loaders, `AsyncTask`, `IntentService`, Android accounts, and direct Android framework access.

## Reuse before replacement

These are the preferred behavior sources for the rewrite:

| Existing area | Reuse or characterize | Target boundary |
| --- | --- | --- |
| `data/calculation`, `data/report`, `data/balancing` | Port deterministic results and golden cases | Pure Kotlin domain services |
| `util/Calculator`, `util/Recurrences`, `util/TimeSpan` | Preserve API behavior with local unit tests | Pure Kotlin domain utilities |
| `model/entity`, `model/dao`, Room migrations | Preserve schema and all v2-v11 upgrade paths | Room repositories and tested migrations |
| `presentation/*Presenter` | Preserve validation/field behavior, remove framework coupling | ViewModels/use cases |
| `util/backup/CSVExportImport`, `CSVConvert` | Preserve file format and locale/ID semantics | Repository-backed codec and storage adapters |
| `util/sync/AbstractSyncProvider` | Preserve provider contract, replace account plumbing | `SyncProvider` interfaces and WorkManager jobs |
| `util/reminder/ReminderService` | Preserve scheduling/notification semantics | WorkManager plus notification adapter |
| Google Drive provider under `src/full` | Keep full-only through build variants | `full` source set |

Do not reuse generated ContentProvider selection/cursor plumbing in new domain code. It remains a
compatibility reference only until its callers are migrated.

## Persistence contracts

- Current Room database version: 11.
- Historical migrations: `app/src/main/assets/migrations/2.sql` through `10.sql`.
- `CarReportDatabase` currently permits main-thread access. New code must not.
- Never use destructive migration fallback.
- A migration task needs representative fixtures for cars, fuel types, refuelings, other costs, and
  reminders, including foreign-key relationships and optional values.

## Target architecture

The first rewrite target remains one `app` module:

```text
me.kuehle.carreport
  app/          Application, activity, Hilt composition, navigation
  domain/       entities, value types, repository interfaces, use cases, calculations
  data/         Room, DataStore, CSV codecs, backup and sync implementations
  feature/      state holders and Compose screens by user capability
  platform/     notifications, storage, clock, work, account/browser adapters
```

Use:

- Kotlin and coroutines/Flow for application control flow.
- Hilt for composition.
- Room 3 for new persistence; keep Room 2 migration compatibility at the boundary if required.
- Compose Material 3 for UI.
- Navigation 3 for typed destinations/back-stack behavior.
- WorkManager for deferrable backup, synchronization, and reminder rescheduling.
- DataStore for preferences and lightweight migration state.

Only split modules when build-time isolation or a verified dependency direction requires it. The
rewrite does not need Kotlin Multiplatform, a reactive framework, or a custom navigation framework.

## High-risk compatibility areas

1. Historical database upgrades and existing installations.
2. CSV import/export delimiters, IDs, foreign keys, dates, locales, and malformed rows.
3. Fuel balancing, consumption, report totals, ordering, and partial refuelings.
4. Reminder dates, boot rescheduling, snooze/dismiss state, and notification permissions.
5. WebDAV, Dropbox, and full-only Google Drive authentication/conflict/error behavior.
6. Scoped-storage backup/restore and older user files.
7. Exported components, runtime permissions, account access, and deep links.

Any task touching these areas needs a compatibility-focused test before implementation.
