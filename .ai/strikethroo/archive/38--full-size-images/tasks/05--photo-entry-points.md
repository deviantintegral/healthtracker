---
id: 5
group: "viewer"
dependencies: [1, 4]
status: "completed"
created: 2026-12-06
skills:
  - swiftui
  - macos-commands
complexity_score: 6
complexity_notes: "Several entry points share one modifier; each is a few lines following existing patterns (Review/Merge focused values)."
execution_profile: "standard-implementation"
---
# Open photos from the Foods list, the Mac menu, Space and scan review

## Objective
Reach the preview from the Foods context menu ("Show Photo"/"Show Photos"), File > Quick Look Photo (⌘Y) and Space on the Mac, tapping a photo in `ScanPhotosView`, and the recipe editor's photo.

## Skills Required
SwiftUI views, macOS menu commands with focused scene values.

## Acceptance Criteria
- [ ] `FoodsView`'s `contextMenu(forSelectionType:)`: for one selected food/recipe with photos, "Show Photos" (front + panel, front first) or "Show Photo" (one); same for a pending scan (front/panel `PendingScan` data). Hidden with no photo; disabled when several items are selected. Accessibility identifiers for UI tests.
- [ ] Mac: File > Quick Look Photo (⌘Y) in a new `Commands` (pattern: `MergeFoodsCommands` / the Review command's focused value), acting on the focused window's selection through a focused scene value published only while no sheet is shown; disabled when the selection has no photo. Space in the Foods list (`.onKeyPress(.space)` on the list, macOS) opens it, and Space closes it (Quick Look panel handles that itself). `grep -rn keyboardShortcut HealthTracker` shows ⌘Y is unused.
- [ ] `ScanPhotosView`: each photo is a button with accessibility label "Show the front photo" / "Show the nutrition panel photo" that opens the preview of that photo, with the scan's other photo alongside (CGImage source). Present from the sheet's root.
- [ ] Recipe editor photo (`RecipePhotoSection`/`RecipeEditor`): tapping the stored photo opens it (plan 18 has landed).
- [ ] Every toolbar/menu presentation follows the `.observes(...)` rule (issue #34) where it presents from a toolbar.
- [ ] Verification: on a Mac VM the macOS and iOS app build with no warnings (`scripts/mac-vm/run.sh macos -only-testing:HealthTrackerTests` and `ios -only-testing:HealthTrackerTests`), else CI.

## Technical Requirements
Use task 4's `.photoPreview` modifier. Use the `Food` typealias. Don't use stored `Binding(get:set:)` freshly built for focused values (issue #194): use a stored binding or plain value + action closure.

## Input Dependencies
Task 1 (`panelPhotoData`), task 4 (helper).

## Output Artifacts
User-facing entry points, with accessibility identifiers for task 6.

## Implementation Notes
<details>
- Find the existing patterns: `grep -rn "FocusedValues\|focusedSceneValue\|MergeFoodsCommands" HealthTracker`. Register the new commands where the others are (`HealthTrackerApp.swift` `.commands { … }`). Put the item in the File menu (`CommandGroup(after: .saveItem)` or wherever File items like Import Recipe live).
- The focused value can be a small struct with `isEnabled` and an `open()` closure, or an `Identifiable` action; follow what Review/Merge do.
- Pending scans: check `PendingScan.frontPhotoData`/`panelPhotoData` and how the Foods list selection represents them (`grep -n "forSelectionType" HealthTracker/Foods/FoodsView.swift`).
- File names: a food's photos use the food's name; a pending scan's use "Front"/"Nutrition Panel" (task 4's helper).
- App code can't be built on Linux; say so.
- Commit as `feat(foods): show food and scan photos full size in Quick Look` with the brief's trailers.
</details>
