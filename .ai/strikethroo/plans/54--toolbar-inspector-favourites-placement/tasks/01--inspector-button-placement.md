---
id: 1
group: "inspector-button"
dependencies: []
status: "completed"
created: 2026-12-09
skills:
  - swiftui-toolbars
complexity_score: 5
complexity_notes: "Two files, platform branches; placement on macOS 27 can only be checked on a Mac (VM or CI)."
execution_profile: "standard-implementation"
---
# Move the Show/Hide Inspector Button (Mac and iPad)

## Objective
On the Mac, show the Show/Hide Inspector button above the inspector column while it is open (as in Xcode), and as the last toolbar item, in its own group, while it is hidden. On iPad, pin the button to the trailing edge with `.topBarPinnedTrailing`. Exactly one `toggle-inspector` exists at a time.

## Skills Required
SwiftUI toolbars on macOS 27 and iPadOS 27.

## Acceptance Criteria
- [ ] macOS: `SectionInspectorModifier` adds a `.toolbar` inside the `.inspector` content (under `#if os(macOS)`) with the toggle (label "Hide Inspector", `sidebar.trailing`, help text, `toggle-inspector`).
- [ ] macOS: `RootView`'s toolbar item is shown only while `inspectorShown` is false, placed after section items (separated by a `ToolbarSpacer`), so it ends up last, after Foods' search field.
- [ ] iPad: the iOS toolbar item uses `placement: .topBarPinnedTrailing`; label, help and identifier unchanged.
- [ ] Comments in `RootView.swift` and `SectionInspector.swift` describe where each platform's button lives.
- [ ] `scripts/mac-vm/run.sh build` reports no warnings (or exits 75: then CI checks it).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI `ToolbarItem`, `ToolbarSpacer(.fixed)`, toolbar content inside `.inspector { }`, `ToolbarItemPlacement.topBarPinnedTrailing` (iOS 27 only, never compiled on macOS). Warning-free code (CI fails on warnings).

## Input Dependencies
Plan 54; `HealthTracker/Inspector/SectionInspector.swift`, `HealthTracker/App/RootView.swift`.

## Output Artifacts
Updated `SectionInspector.swift` and `RootView.swift`.

## Implementation Notes
<details>

- App code cannot be built on Linux. Verify with `scripts/mac-vm/run.sh build` (exit 75 means no VM: don't wait).
- In `SectionInspectorModifier.withInspector`, inside the `.inspector(isPresented:)` closure, after `.inspectorColumnWidth(...)`, add under `#if os(macOS)` a `.toolbar { ToolbarItem { Button { isPresented = false } label: { Label("Hide Inspector", systemImage: "sidebar.trailing") }.help("Hide Inspector").accessibilityIdentifier("toggle-inspector") } }`. The inspector column's toolbar only exists while the column is shown, so the label is always "Hide".
- In the iOS `.toolbar` of the same modifier, change `ToolbarItem {` to `ToolbarItem(placement: .topBarPinnedTrailing) {`.
- In `RootView`'s macOS `content`, show the item only while hidden: `if !inspectorShown { ToolbarSpacer(.fixed); ToolbarItem { … "Show Inspector" … } }`. Keep the identifier, symbol and help.
- Don't change the View menu's `InspectorCommands` (⌃⌘I). No new identifier, no UI test changes.
- Update the comments in `RootView` and the extension-point comment in `SectionInspector.swift` (step 1 says where the Mac's button is).
- If screenshots show macOS won't put the button above the inspector or after search with standard API, stop and report: the plan forbids another layout without asking.
</details>
