---
id: 5
group: "app"
dependencies: [4]
status: "completed"
created: 2026-12-04
skills:
  - swiftui
  - xcuitest
complexity_score: 6
complexity_notes: "Wiring, annotations and the prefilled New Food route are small individually; the UI test proves the route, so they stay together."
---
# App integration, CI and the prefilled New Food UI test

## Objective
Link HealthIntents into the app on iOS and macOS, register its dependency, keep the Spotlight index current, annotate on-screen rows, add the "open New Food with a name" route, run the package tests in CI and capture the prefilled form on iPhone, iPad and Mac in light and dark mode.

## Skills Required
SwiftUI app wiring; XCUITest.

## Acceptance Criteria
- [x] `project.yml` lists `HealthIntents` for both destinations; `xcodegen generate` is run on CI (never committed).
- [x] At launch the app registers `HealthIntentsEnvironment` and starts the index observer (save notifications, plus a versioned reindex).
- [x] Log entry rows and Weight rows carry `.appEntityIdentifier` annotations. (Today shows totals only, so it has no entry rows to annotate.)
- [x] The New Food route opens the Foods section's New Food form with only the name filled in, through presentation state that follows the `.observes(sheet == nil)` rule.
- [x] `.github/workflows/ci.yml` runs `swift test --package-path Packages/HealthIntents`, and the iPad step includes the new UI test; `actionlint` passes.
- [x] A UI test launched with a test argument shows the prefilled form for "Banana bread" and "Grandma's sourdough banana bread with walnuts", with screenshots in light and dark mode.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI, App Intents view annotations, XCUITest. App code can't build in the VM: CI is the check.

## Input Dependencies
Task 4.

## Output Artifacts
App wiring, CI change and UI test screenshots for the PR.

## Implementation Notes
<details>

- A small `@Observable` `SiriRequests` in the app holds a pending New Food name; `RootView` switches to Foods and `FoodsView` presents `NewFoodSheet(draft:)` with the name.
- No menu commands: recorded exception (Siri and Shortcuts are system entry points; New Food keeps File > New Food).
- Tests: test philosophy — "write a few tests, mostly integration"; the UI test covers the critical route only.
</details>
