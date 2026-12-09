---
id: 6
group: "health"
dependencies: [1]
status: "completed"
created: 2026-12-09
skills:
  - healthkit
  - swift
complexity_score: 5
execution_profile: "demanding"
---
# HealthSync: read date of birth, biological sex and height

## Objective
Let iOS read the profile from Apple Health: read authorization for date of birth, biological sex and height, a gateway method returning a plain profile value, and fake-gateway support, with HealthSync tests.

## Skills Required
HealthKit gateway pattern; Swift.

## Acceptance Criteria
- [ ] `HealthGateway` gains a method returning optional birth date, sex (HealthCore's `BodySex`; "other" or not set → `.notSet`) and latest height in cm; errors map to nil fields. Only `HealthKitGateway` imports HealthKit.
- [ ] `requestAuthorization` includes date of birth, biological sex (characteristic types, a read path next to the quantity mapping) and height.
- [ ] `FakeHealthGateway` returns a configurable profile; a HealthSync test checks the app-facing API returns it and maps unknowns.
- [ ] `HealthTracker/Info.plist`'s `NSHealthShareUsageDescription` mentions the profile reads, worded per `docs/ui-text.md`, preprocessor-safe (no odd number of apostrophes on a line).
- [ ] Mac: `scripts/mac-vm/run.sh packages` passes (or exit 75 noted).

## Technical Requirements
`Packages/HealthSync/Sources/HealthSync/` (`HealthGateway.swift`, `HealthKitGateway.swift`, `FakeHealthGateway.swift`, `HealthSyncEngine.swift` if it's the app's entry point), HealthSync tests, `HealthTracker/Info.plist`.

## Input Dependencies
Task 1's `BodySex`.

## Output Artifacts
A profile read API used by Settings' Fill from Health (task 8).

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and integration points; not framework behaviour, trivial getters/setters or obvious code. Combine related scenarios into one test where it reads well.

- `HKHealthStore.dateOfBirthComponents()` and `biologicalSex()` throw; latest height is a sample query sorted by end date, limit 1, in centimetres.
- Real Health reads can't be verified in VMs or CI: say so in the task output.
</details>
