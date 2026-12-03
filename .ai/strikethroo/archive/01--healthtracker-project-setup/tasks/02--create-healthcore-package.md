---
id: 2
group: "core"
dependencies: [1]
status: "completed"
created: 2026-12-03
skills:
  - swift
  - swift-testing
complexity_score: 4
execution_profile: "standard-implementation"
---
# Create the HealthCore Swift package with tests

## Objective
Create `Packages/HealthCore`, a platform-neutral SwiftPM library holding a small piece of real domain logic, with a few meaningful tests that pass on Linux.

## Skills Required
swift (SwiftPM, Foundation), swift-testing (Swift Testing or XCTest).

## Acceptance Criteria
- [x] `cd Packages/HealthCore && swift test` exits 0 on the Linux VM and reports at least 3 passing tests.
- [x] `grep -rnE 'import (SwiftUI|UIKit|AppKit|HealthKit|Combine)' Packages/HealthCore` prints nothing.
- [x] `Package.swift` declares platforms `.iOS("27.0")` and `.macOS("27.0")`, a library product `HealthCore`, target `HealthCore` and test target `HealthCoreTests`.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Path: `Packages/HealthCore/` with `Package.swift`, `Sources/HealthCore/`, `Tests/HealthCoreTests/`.
- `swift-tools-version` should match the installed toolchain's major.minor (check `swift --version`). It must be at least 6.0.
- Only the Swift standard library and Foundation may be imported.
- Domain logic (keep it this small, as it's placeholder logic for setup, not a feature):
  - `public struct HealthSample: Equatable, Sendable { public let date: Date; public let value: Double }`
  - `public struct DailySummary: Equatable, Sendable { public let day: DateComponents /* year, month, day */ ; public let count: Int; public let total: Double; public let minimum: Double; public let maximum: Double; public var average: Double { total / Double(count) } }`
  - `public enum DailySummarizer { public static func summarize(_ samples: [HealthSample], calendar: Calendar) -> [DailySummary] }`. It groups samples by calendar day in the given calendar's time zone and returns them sorted by day ascending. Empty input returns `[]`.

## Input Dependencies
Task 1: a working `swift` toolchain.

## Output Artifacts
The `HealthCore` library product, used by the app (task 3) and CI (task 4). The app will display something from `DailySummarizer`.

## Implementation Notes
<details>
Test philosophy, "write a few tests, mostly integration":
- Write tests for custom business logic and algorithms, critical data transformations, edge cases and error conditions in core functionality, and complex calculation logic.
- Do not write tests for third-party/framework functionality, trivial getters/setters, static configuration, or obvious functionality that would break immediately if incorrect.
- Combine related scenarios; favor critical-path coverage over per-method unit tests.

Steps:
1. `mkdir -p Packages/HealthCore` and write `Package.swift` by hand (don't use `swift package init`, so no extra files get created). Set platforms to `[.iOS("27.0"), .macOS("27.0")]`. Platforms are ignored on Linux, which is fine. If the tools version doesn't accept the string form, use `.iOS(.v27)`/`.macOS(.v27)` only if they exist; the string form should work.
2. Implement `HealthSample`, `DailySummary` and `DailySummarizer` in `Sources/HealthCore/DailySummarizer.swift`. Use `calendar.dateComponents([.year, .month, .day], from:)` as the grouping key. Sort output by `calendar.date(from: key)`.
3. Tests in `Tests/HealthCoreTests/DailySummarizerTests.swift`. Prefer Swift Testing (`import Testing`, `@Test`, `#expect`). If it doesn't build on this Linux toolchain, use XCTest. Write about 3 tests:
   - Samples on two different days (out of order) produce two summaries with correct count/total/min/max/average, sorted ascending.
   - Day boundaries respect the calendar's time zone: build a `Calendar(identifier: .gregorian)` with `timeZone = TimeZone(identifier: "America/Toronto")!`, and check that 23:30 and 00:30 local land on different days while 00:10 and 23:50 on the same local day group together.
   - Empty input returns `[]`.
4. Run `swift test` from `Packages/HealthCore` and confirm it passes. Make sure `.build/` isn't committed (task 5 adds the ignore rule; just don't `git add` it).
</details>

Outcome: Swift Testing, 3 tests passing on Linux. Orchestrator lowered swift-tools-version from 6.4 to 6.0 so Xcode 27 and the CI container are not forced onto 6.4; tests re-run green.
