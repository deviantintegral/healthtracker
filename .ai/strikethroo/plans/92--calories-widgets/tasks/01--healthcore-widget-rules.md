---
id: 1
group: "healthcore"
dependencies: []
status: "in-progress"
created: 2026-12-29
skills:
  - swift
  - swift-testing
complexity_score: 5
execution_profile: "standard-implementation"
---
# HealthCore: widget snapshot, states and timeline

## Objective
Put every decision about what the Calories widget says in HealthCore's new `Widgets/` folder, tested on Linux.

## Skills Required
swift, swift-testing

## Acceptance Criteria
- [ ] `WidgetSnapshot` holds only a format version, the day, eaten, goal, remaining, the energy unit, the three macros (grams, lower bound or not listed) and when it was made; another version doesn't decode.
- [ ] The display state for a snapshot, time and time zone is current, waiting (its day isn't today, earlier or later) or no data, with the texts in the plan.
- [ ] The timeline has the figures now and a waiting entry at the start of the next day in the given zone, asks again then, and asks again after an hour with no data.
- [ ] The reload rule answers yes when a shown whole number, macro, unit or day differs, or the last write is over an hour old.
- [ ] `WatchComplication` can be built from plain figures, and `git diff origin/main -- Packages/HealthCore/Tests/HealthCoreTests/WatchComplicationTests.swift` is empty.
- [ ] `cd Packages/HealthCore && swift test -Xswiftc -warnings-as-errors` passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
Foundation only. `Packages/HealthCore/Sources/HealthCore/Widgets/`, `Watch/WatchComplication.swift`, tests in `WidgetCaloriesTests.swift`.

## Input Dependencies
None.

## Output Artifacts
The types tasks 3, 4 and 5 use.

## Implementation Notes
<details>
Reuse `LoggedDay.start(in:)`, `Macro`, `Nutrient` formatting and `WatchGlanceText`. Text uses curly apostrophes. Test midnight, a daylight-saving day, zone changes both ways, kilojoules, over, no goal, unlisted and incomplete macros. Write a few tests, mostly integration. Test custom logic, critical paths, edge cases, error conditions and integration points. Don't test framework or library behaviour, trivial accessors or static configuration. Combine related scenarios in one test.
</details>
