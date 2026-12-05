---
id: 1
group: "shared-rules"
dependencies: []
status: "completed"
created: 2026-12-05
skills:
  - swift
  - unit-testing
complexity_score: 4
---
# HealthCore watch messages and rules

## Objective
Add the Foundation-only types both devices share (`WatchSnapshot`, `WatchLogRequest`, the reply, the request ledger and the weight picker rules) to HealthCore, declare watchOS 26 in its `Package.swift`, and test them on Linux.

## Skills Required
Swift (Codable, Measurement), Swift Testing.

## Acceptance Criteria
- [ ] `Packages/HealthCore/Package.swift` declares `.watchOS("26.0")`; no other package changes platforms.
- [ ] `HealthCore/Watch/` holds the snapshot (format version, day, eaten/goal/remaining kcal, made-at, energy and weight units, last weight, up to 20 foods), the request (version, ID, tap time, food or weight payload), the reply, the food-list rule (favourites first, no duplicates, capped, foods with no amount left out), staleness, request validation (unknown version, weight out of range), the last-100 request ledger and the weight picker rules (bounds, 0.1 step, starting value, conversion).
- [ ] `cd Packages/HealthCore && swift test -Xswiftc -warnings-as-errors` passes, including a test that every 0.1 lb step round-trips through kilograms.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only. `SiriAnswers.WeightUnit` gains `Codable`.

## Input Dependencies
None.

## Output Artifacts
Types used by tasks 2, 3 and 4.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test custom rules (food list, staleness, versioning, picker), not Codable itself beyond one round trip each. Don't test framework behaviour or trivial getters.
</details>
