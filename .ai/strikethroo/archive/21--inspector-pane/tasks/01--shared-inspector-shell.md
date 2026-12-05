---
id: 1
group: "inspector-shell"
dependencies: []
status: "completed"
created: 2026-12-04
skills:
  - swiftui
complexity_score: 5
---
# Shared inspector shell in every section

## Objective
Move `.inspector` from `RootView` into each section, shown by default on Mac and regular-width iPad, with one layout (`InspectorPane`), one empty and multiple-selection state, one Show/Hide button, View > Show/Hide Inspector (⌃⌘I) and a shared commit-on-submit-or-focus-loss helper. Document the extension point for plans 29, 30 and 31.

## Skills Required
SwiftUI (`inspector`, `InspectorCommands`, scene storage, size classes).

## Acceptance Criteria
- [x] `RootView` keeps `@SceneStorage("inspectorShown")`, defaulting to `true`, on macOS and iOS, and passes it to `SectionView` as a binding; the macOS placeholder inspector and toolbar toggle are gone from `RootView`.
- [x] A `HealthTracker/Inspector/` folder holds `InspectorPane` (title, optional summary, grouped content), the "Nothing Selected" empty state with a hint, the "N Items Selected" state, a `sectionInspector` modifier that adds the inspector and the Show/Hide toolbar button (iOS: regular width only), and the shared commit helper.
- [x] Today, Trends, Foods and Weight show the shared empty state; TodayView's change is limited to applying the modifier.
- [x] `InspectorCommands()` is in the app's commands; `grep -rn keyboardShortcut HealthTracker` shows no ⌃⌘I clash.
- [x] The macOS and iOS app targets build on the Mac VM (`scripts/mac-vm/run.sh macos` / `ios`).

## Technical Requirements
SwiftUI `.inspector(isPresented:)`, `.inspectorColumnWidth(min: 240, ideal: 300)`, `InspectorCommands`, `@Environment(\.horizontalSizeClass)`.

## Input Dependencies
None.

## Output Artifacts
`InspectorPane`, `sectionInspector`, the commit helper; used by task 2 and plans 29–31.

## Implementation Notes
<details>
Keep `TodayView` edits to the single modifier line (plan 22 edits TodayView in parallel). The doc comment on `sectionInspector` is the documented extension point: a section passes its content view built from `InspectorPane`, or the empty state until it has one.
No new test: framework wiring, covered by task 3's UI tests.
</details>
