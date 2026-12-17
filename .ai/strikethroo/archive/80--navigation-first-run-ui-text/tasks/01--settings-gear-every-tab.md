---
id: 1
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
# Settings gear on every iPhone and iPad tab

## Objective
Show the Settings gear at the leading edge of every tab's bar on iPhone and iPad, with one Settings sheet per window, and prove it with a gate test (plan 80, "Settings Gear on Every Tab"; finding D4).

## Skills Required
SwiftUI toolbars and sheets; XCUITest.

## Acceptance Criteria
- [ ] In `HealthTracker/App/RootView.swift`'s iOS `content`, every section's `NavigationStack` has `ToolbarItem(placement: .topBarLeading)` with `Button("Settings", systemImage: "gearshape")`, identifier `open-settings`, as the first leading item. The `if section == .today` condition is gone.
- [ ] The `.sheet(isPresented: $settingsShown) { SettingsView().uiTestColorScheme() }` sits once on the `TabView`, not on the button. `settingsShown` keeps feeding `claimWelcome()` and `canPresentOpenedFile`.
- [ ] The Mac is unchanged.
- [ ] `HealthTrackerUITests/SettingsTests.swift` has an iOS-only gate test (for example `testSettingsFromEveryTab`): for each of `today`, `log`, `foods`, `weight`, `trends` it selects the tab, finds the hittable `open-settings`, records its frame's `minX`, presses it, sees `settings-root`, and closes Settings; all `minX` values agree within 1 point. `testEvidenceSettingsPanes` (or a new `testEvidence…` in the same class) adds screenshots of Log's and Foods' bars.
- [ ] The comment in `showSettings` (`HealthTrackerUITests/UITestSupport.swift`) no longer says Today holds the button.
- [ ] `grep -n "if section == .today" HealthTracker/App/RootView.swift` prints nothing; `.github/scripts/ui-test-selection.sh --check` passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI `ToolbarItem(placement: .topBarLeading)`, `.sheet(isPresented:)`; XCUITest frames.

## Input Dependencies
None. Merge `main` first (plans 69 and 75 change Today and Foods).

## Output Artifacts
Gear on every tab; a gate test in `SettingsTests`.

## Implementation Notes
<details>
- Foods already has `ToolbarItem(placement: .topBarLeading) { EditButton() }`; the gear must come first. Toolbar content from `RootView` (outer) and from `FoodsView` (inner) merge; check the order in a screenshot. If Edit comes first, declare the gear in each section with an explicit order, or keep it in `RootView` and verify with the iOS screenshot.
- iPad: `.sidebarAdaptable` may put its own sidebar button at the leading edge. Check the iPad screenshot (CI's iPad job runs with the `ui-evidence` label). If gear and sidebar button crowd each other, use `.topBarLeading` on iPhone only (`UIDevice.current.userInterfaceIdiom == .phone` or a horizontal size class check) and the default placement on iPad, and say so in the PR.
- `open-settings` now exists once per tab. In the new test select the tab first, then use `app.buttons.matching(identifier: "open-settings").allElementsBoundByIndex.first { $0.isHittable }`.
- Don't touch Trends' and Today's own `SettingsView(initialPane: .myGoals)` sheets.
- App code can't be built on Linux; use `scripts/mac-vm/run.sh build` and `ios --changed`.
</details>
