# Domain glossary

This glossary is the shared language for product issues, RFCs, ADRs, domain code, tests, and reviews.
Definitions describe Car Report's behavior, not Room/Android implementation details. A term marked
as a candidate DDD role must still be confirmed by invariants and migration evidence before it is
used as an architectural boundary.

## Car

- **Kind:** entity; candidate aggregate root and primary tracking context.
- **Purpose:** represents one physical vehicle and the scope in which its usage, costs, and
  reminders are interpreted.
- **Stores:** display name, color, initial mileage, and optional suspension date.
- **Used by:** `Refueling`, `OtherCost`, and `Reminder`; reports and calculations aggregate their data
  per Car. Onboarding ensures normal use starts after a Car exists.
- **Invariant:** operational records reference one Car. Deleting a Car currently cascades dependent
  refuelings, other costs, and reminders through persistence constraints.
- **Origin:** present in the initial 2012 commit; first-start onboarding was added in commit
  `838a7be`.
- **Issue/ADR:** [CR-1](https://github.com/axtox/car-report/issues/1),
  [ADR-001](adrs/ADR-001-car-primary-tracking-context.md).

## FuelType

- **Kind:** reference entity.
- **Purpose:** classifies a refueling's fuel and its reporting category.
- **Stores:** display name and optional category.
- **Used by:** `Refueling` records and fuel-consumption/price calculations.

## Refueling

- **Kind:** event entity.
- **Purpose:** records one fuel purchase or partial fill for a Car.
- **Stores:** date, mileage, volume, price, partial-fill flag, note, Car reference, and FuelType
  reference.
- **Used by:** consumption, fuel-price, mileage, and balancing calculations.
- **Invariant:** it belongs to one Car and one FuelType.

## OtherCost

- **Kind:** event entity, optionally recurring definition.
- **Purpose:** records a non-refueling financial item associated with a Car.
- **Stores:** title, date, optional mileage, price, recurrence rule and multiplier, optional end
  date, note, and Car reference.
- **Used by:** costs reports, reminders around mileage/date, and backup/CSV workflows.

## Reminder

- **Kind:** rule/state entity.
- **Purpose:** schedules a future maintenance or action for a Car by time, distance, or both.
- **Stores:** title, start date/mileage, time-span rule, distance rule, notification dismissal state,
  snooze time, and Car reference.
- **Used by:** notification scheduling, report navigation, and reboot/background rescheduling.

## Report

- **Kind:** derived read model.
- **Purpose:** summarizes persisted Car data without becoming a separate source of truth.
- **Used by:** fuel consumption, fuel price, mileage, and cost views.
- **Invariant:** report changes must not silently change the underlying calculation result or data.

## Backup

- **Kind:** application/platform capability.
- **Purpose:** exports and restores the persisted Car Report data while preserving user data
  compatibility.
- **Not a domain entity:** backup formats and storage access live at adapter boundaries.

## SyncProvider

- **Kind:** infrastructure port/adapter.
- **Purpose:** exchanges the persisted application state with local or remote storage.
- **Used by:** WebDAV, Dropbox, local backup-related flows, and full-only Google Drive.
- **Invariant:** outcomes and conflict/error semantics are contracts; provider SDK types must not leak
  into the domain.
