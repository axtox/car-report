# Architecture

The durable domain vocabulary is in [DOMAIN-GLOSSARY.md](DOMAIN-GLOSSARY.md). Significant choices
and their evidence are in [the ADR catalog](adrs/README.md). Competing proposal paths are recorded
as [RFCs](rfcs/README.md), but an RFC alone is never the implementation decision. Feature issues
summarize the small relevant slice of those artifacts but do not replace them.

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

Use an Onion/Clean Architecture dependency rule, adapted to Android rather than copying C# project
ceremony. The first rewrite target remains one `app` module:

```text
me.kuehle.carreport
  app/          Application, activity, Hilt composition, navigation
  feature/      ViewModels, immutable UI state, Compose screens by user capability
  application/  use cases, transaction boundaries, repository and service ports
  domain/       entities, value types, invariants, calculations, domain services
  data/         Room, DataStore, CSV, backup, and sync adapter implementations
  platform/     notifications, storage, clock, work, account/browser adapters
```

Dependencies point inward:

```text
app / feature / data / platform
                ↓
            application
                ↓
              domain
```

- `domain` has no Android, Room, DataStore, Hilt, network, UI, or file-system dependency.
- `application` depends on `domain` and defines small ports for persistence, clock, files,
  notifications, sync, and other infrastructure.
- `feature` ViewModels call application use cases and map results to immutable UI state. They do not
  query Room or sync providers directly.
- `data` and `platform` implement application ports. Flavor-specific implementations stay in
  `src/foss` and `src/full`.
- `app` is the composition root: Hilt bindings, navigation, workers, and Android entry points.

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

## SOLID and DDD rules

Use SOLID through concrete seams that improve replacement and testability:

- Single responsibility: one class owns one change reason; a ViewModel does not become a service
  container.
- Open/closed: extend provider or calculation behavior through small ports rather than branching in
  unrelated callers.
- Liskov: adapter implementations honor the same contract and typed error semantics.
- Interface segregation: prefer one-purpose ports such as `FuelRepository` or
  `BackupFileStore` over a repository with unrelated operations.
- Dependency inversion: use cases depend on ports; Room, WorkManager, WebDAV, Dropbox, and Android
  framework types depend on the application/domain boundary.

Use DDD where the language and invariants are real:

- Keep the existing vocabulary: car, refueling, other cost, reminder, report, backup, and
  synchronization.
- Model durable invariants as entities, immutable value types, and domain services. Examples
  include fuel quantities, odometer readings, monetary amounts, recurrence, and balancing rules.
- Treat a consistency boundary as an aggregate only when several values must change together.
- Define repositories for aggregate roots, not for every Room entity.
- Use domain events or messages only when they replace a real coupling or cross-boundary side
  effect. Do not add event buses, generic command mediators, or mapping frameworks speculatively.

## Clean code and reuse

Apply the Ponytail rule: the smallest complete design wins after the behavior and boundary are
understood.

- Prefer composition, pure functions, immutable state, and intent-revealing names.
- Keep use cases and test fixtures focused; extract a helper only when it removes repeated logic or
  owns a real invariant.
- Do not add `BaseRepository`, generic managers, reflection mappers, marker abstractions, or a
  layer/class that only forwards calls.
- Keep Android DTOs, Room entities, and provider data outside the domain. Map explicitly at adapter
  boundaries.
- Return typed outcomes/errors from adapters; never hide failure with broad catches or empty
  fallback data.
- Prefer fake ports and representative fixtures in tests over mocks of implementation details.
- A larger abstraction is allowed only when a compatibility boundary, flavor isolation, migration,
  or tested replacement requirement makes it necessary.

The target is readable, reusable business code—not maximum layering or framework imitation.

## High-risk compatibility areas

1. Historical database upgrades and existing installations.
2. CSV import/export delimiters, IDs, foreign keys, dates, locales, and malformed rows.
3. Fuel balancing, consumption, report totals, ordering, and partial refuelings.
4. Reminder dates, boot rescheduling, snooze/dismiss state, and notification permissions.
5. WebDAV, Dropbox, and full-only Google Drive authentication/conflict/error behavior.
6. Scoped-storage backup/restore and older user files.
7. Exported components, runtime permissions, account access, and deep links.

Any task touching these areas needs a compatibility-focused test before implementation.
