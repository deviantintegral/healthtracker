---
id: 1
group: "healthcore"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - swift
  - swift-testing
complexity_score: 5
execution_profile: "standard-implementation"
---
# Snapshot v2 meals, search messages and offline filter in HealthCore

## Objective
Carry today's meals in `WatchSnapshot` (format version 2), add the search request and reply messages, and the offline filter over the snapshot's foods, all in HealthCore's `Watch/` folder and tested on Linux.

## Skills Required
swift, swift-testing

## Acceptance Criteria
- [x] `WatchSnapshot.currentFormatVersion == 2`; `WatchSnapshot` has `meals: [Meal]` (type, time, kilocalories, entries with name and kilocalories, a count of entries left out) and `maximumMealEntries = 30`.
- [x] A HealthCore builder sorts meals by time, drops meals with no entries, and trims to 30 entries across the day, counting what it left out per meal.
- [x] `WatchSearchRequest` (format version, id, text) and `WatchSearchReply` (format version, requestID, foods) round-trip, reject other versions, and have `WatchMessageKey` keys.
- [x] `WatchFoodSearch.filter` matches name or brand case- and diacritic-insensitively; empty text returns everything.
- [x] A full snapshot (20 foods, 30 entries, long names) encodes under 16 KB.
- [x] `cd Packages/HealthCore && swift test -Xswiftc -warnings-as-errors` passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation-only Codable types, `WatchCoding`, Swift Testing.

## Input Dependencies
None.

## Output Artifacts
The formats HealthStore (task 2) and the watch and iPhone apps (task 3) use.

## Implementation Notes
<details>
Keep the message formats extensible for plans 47 and 48: new types with their own version, keys in `WatchMessageKey`. Tests: write a few tests, mostly integration; test custom logic (trimming, ordering, filter, version checks), not framework code.
</details>
