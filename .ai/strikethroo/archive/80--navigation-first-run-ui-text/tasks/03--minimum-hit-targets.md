---
id: 3
group: "navigation"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - xcuitest
complexity_score: 4
execution_profile: "standard-implementation"
---
# 44-point hit targets for icon-only controls on iOS

## Objective
Add one shared modifier that gives icon-only controls a 44 × 44 point minimum hit area on iOS, apply it to the small controls in rows and banners, and assert the sizes in a gate test (plan 80, "Larger Hit Targets"; finding D7).

## Skills Required
SwiftUI; XCUITest.

## Acceptance Criteria
- [ ] A `minimumHitTarget()` `View` extension in `HealthTracker/Shared/` (for example `HitTarget.swift`): on iOS `.frame(minWidth: 44, minHeight: 44).contentShape(.rect)`; on macOS it returns the view unchanged.
- [ ] Applied to the Log's Previous Day and Next Day buttons (`Log/DayNavigation.swift`), `FavoriteButton` (`Foods/Favorites.swift`), Today's per-meal Add Food button if it still exists, the Log Again banner's Dismiss (`Log/LogView.swift`) and every other icon-only `Button` with `.labelStyle(.iconOnly)` in a list row or banner under `HealthTracker/` (including those plans 70 to 72 added, and Trends' inspector Previous/Next if icon-only). Toolbar items are left alone.
- [ ] A gate test on iOS asserts `frame.width >= 44 && frame.height >= 44` for the Log's "Previous Day" and "Next Day" buttons (found by label) and for one favourite star (`entry-star-<name>`) in Add Food. It lives in existing classes that open those screens (for example `QuickLoggingTests` and `AddFoodTests`), so the selection map needs no new class.
- [ ] Log, Add Food and Today screenshots show no unexpected change in row heights.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI `frame(minWidth:minHeight:)`, `contentShape(.rect)`, `#if os(iOS)`; XCUITest `XCUIElement.frame`.

## Input Dependencies
None. Merge `main` first so new controls from plans 69 to 72 are covered.

## Output Artifacts
`minimumHitTarget()` and its uses; frame assertions.

## Implementation Notes
<details>
- Find candidates with `grep -rn "labelStyle(.iconOnly)" HealthTracker/`; skip ones inside `ToolbarItem`.
- Put the modifier after `.labelStyle(.iconOnly)` / `.buttonStyle(.borderless)` on the `Button`, so the button's tappable area grows, not only its label.
- XCUITest reports frames in points.
- Tests: "write a few tests, mostly integration"; one frame assertion per control kind is enough.
- App code can't be built on Linux; use the Mac VM.
</details>
