# ADR-001: Car as the primary tracking context

- Status: Accepted (historical reconstruction)
- Type: Domain boundary
- Date: 2012-06-11; reconstructed 2026-12-23
- Decision owner: Car Report maintainers
- Related issues: [CR-1: Onboarding](https://github.com/axtox/car-report/issues/1)
- Affected glossary terms: Car, Refueling, OtherCost, Reminder, Report
- Considered RFCs: None; the original decision predates this proposal workflow.
- Selected RFC: None; this is a historical reconstruction.
- Supersedes: None

## Context and problem statement

Car Report stores mileage, fuel purchases, other costs, reminders, and reports for one or more
vehicles. A record without a vehicle would have ambiguous report scope, deletion behavior, and
initial-mileage calculations. The app must therefore establish a tracking context before normal
use.

## Decision drivers

- Preserve independent usage, costs, reminders, and reports per vehicle.
- Support multiple Cars while selecting one default/active Car.
- Give dependent records a single referential owner.
- Make onboarding explicit after the historical default-Car behavior.
- Preserve cascade/delete and migration semantics.

## Considered options

### Car as the shared parent

- Benefit: all operational records have an explicit ownership scope.
- Benefit: reports and latest-mileage calculations can be evaluated per vehicle.
- Cost/risk: Car deletion must define dependent-data behavior.

### One global stream of records

- Benefit: simpler initial schema.
- Bad: multi-vehicle data cannot be isolated or compared reliably.
- Bad: reminders and reports need an implicit vehicle rule.

### Separate storage per Car

- Benefit: strong physical separation.
- Bad: substantially complicates backup, synchronization, migrations, and cross-car selection.

These alternatives are reconstructed for clarity; the original 2012 decision discussion is not
available in the repository.

## Decision

Use Car as the primary tracking context. Refueling, OtherCost, and Reminder records reference one
Car; reports derive from that context; normal app use begins only after at least one Car exists.

This is a domain boundary, not yet proof that Car is the final DDD aggregate root. The rewrite must
confirm transaction and invariant requirements before naming the aggregate. The legacy rule is the
compatibility constraint: every migrated operational record keeps the same Car ownership.

## Consequences

- Good: every usage/cost/reminder record has a clear product meaning and reporting scope.
- Good: onboarding can validate the one prerequisite needed before normal operation.
- Good: initial mileage provides a stable baseline for report and cost calculations.
- Bad: deleting a Car affects dependent records and therefore requires explicit destructive-action
  safeguards.
- Bad: historical schemas and imports must preserve Car references and cascade semantics.
- Unknown: whether future Kotlin domain code should model the full Car graph as one aggregate or
  keep smaller entities coordinated through application services.
- Revisit when: cross-Car transfer, shared records, or a different multi-vehicle model is proposed.

## Confirmation

- Every Refueling, OtherCost, and Reminder has a `car_id` foreign key.
- Existing migration scripts recreate these references and cascade deletion.
- FirstStartActivity returns to normal use only when `CarPresenter.getCount() > 0`.
- CarPresenter derives latest mileage from the Car baseline plus associated records.
- Migration, CSV round-trip, backup/restore, deletion, and onboarding tests must preserve these
  contracts.

## Evidence and confidence

- Initial Car model and schema:
  [80d172a](https://github.com/axtox/car-report/commit/80d172a0205fbbe3065eff3a0ddc990c29724be11a5cf5852683737bb1bda87b)
- First-start behavior:
  [838a7be](https://github.com/axtox/car-report/commit/838a7be2538d1a65a1bb7ff0afb271550d4ce684cbc5d69e3051d1c4631fe49f)
- Explicit cascading Car ownership:
  [f9b78c4](https://github.com/axtox/car-report/commit/f9b78c4c81cc392732b91b937f77f03074f9688064b288386f7c818ba84c123e)
- Current entity references: `Car`, `Refueling`, `OtherCost`, and `Reminder` Room entities.
- Confidence: High that Car is the primary tracking context; Medium for the reconstructed original
  rationale because the original discussion was not retained.
