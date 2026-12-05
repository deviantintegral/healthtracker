---
id: 1
group: "evidence-tests"
dependencies: []
status: "completed"
created: 2026-12-05
skills:
  - swiftui
  - xcuitest
complexity_score: 5
execution_profile: "demanding"
---
# In-place colour scheme switch for UI tests

## Objective
Let a running UI test change the app's forced colour scheme without relaunching, through a Darwin notification the app observes only under `-ui-testing`, plus a `UITestSupport.swift` helper that switches and waits for the change to show.

## Skills Required
SwiftUI (an observable override read by every `.preferredColorScheme(UITestSeed.colorScheme)` call site) and XCUITest (the helper in the UI test target).

## Acceptance Criteria
- [x] `UITestSeed` holds the forced colour scheme as observable state, seeded from `-ui-appearance` at launch. Every existing `.preferredColorScheme(UITestSeed.colorScheme)` call site (RootView, HealthTrackerApp x3, TodayView) re-renders when it changes.
- [x] The app observes a Darwin notification (`CFNotificationCenterGetDarwinNotifyCenter`) only when `UITestSeed.isUITesting`, for `ca.furrypaws.healthtracker.uitest.appearance.dark` and `.light`. Posting one sets the override on the main actor.
- [x] `UITestSupport.swift` gains `setAppearance(_ appearance: String, in app: XCUIApplication)`, which posts the notification from the test runner and waits until the app reports the change, through a marker that never shows in screenshots.
- [x] Larger text is not switched in place (it keeps `-UIPreferredContentSizeCategoryName`).
- [x] No build warnings on iOS or macOS.
- [x] Verified on a Mac VM on macOS and the iPhone simulator with a test using the helper: the screenshots show the switched appearance. If the notification doesn't reach the app in the iOS Simulator, iOS falls back to `XCUIDevice.shared.appearance` (reset in tearDown) with the app following the system appearance, and macOS keeps the notification.

## Technical Requirements
- Files: `HealthTracker/App/UITestSeed.swift`, `HealthTracker/App/RootView.swift`, `HealthTracker/App/HealthTrackerApp.swift`, `HealthTracker/Today/TodayView.swift`, `HealthTrackerUITests/UITestSupport.swift`.
- Swift 6 strict concurrency: a `@convention(c)` callback with no captured context, hopping to the main actor.
- Posting: `CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName(name as CFString), nil, nil, true)`.

## Input Dependencies
None.

## Output Artifacts
The `setAppearance(_:in:)` helper, used by task 2.

## Implementation Notes
<details>
Make `UITestSeed.colorScheme` read from an `@Observable @MainActor final class` singleton, so SwiftUI tracks it in each `body` that reads it. Check every call site reads it inside a `body`.

The marker: something with no visual footprint that XCUITest can query, for example a tiny, nearly transparent element with identifier `ui-appearance-dark`/`ui-appearance-light`, added only under `-ui-testing`. Make sure it does not change any screenshot noticeably and doesn't interfere with existing queries.

No new unit tests: the evidence tests in task 2 exercise it. Never run `osascript` on the guests. Use `scripts/mac-vm/run.sh` (exit 75 means no VM was free).
</details>
