---
id: 1
group: "add-food-dialog"
dependencies: []
status: "in-progress"
created: 2026-12-05
skills:
  - swiftui
complexity_score: 3
---
# Take Scan Label out of Add Food's primary slot and offer it in the empty states

## Objective
In `HealthTracker/Log/EntryForm.swift`, stop drawing Scan Label as the macOS sheet's default button, and add a Scan Label action to the "No Foods" and no-results overlays.

## Skills Required
SwiftUI toolbars, sheets and `ContentUnavailableView` on iOS and macOS.

## Acceptance Criteria
- [ ] On macOS, Scan Label is in a toolbar placement that isn't the sheet's default button (`.automatic`, as `MacCamera`'s Retake); on iOS it stays a trailing `.primaryAction` icon. Label, `text.viewfinder` icon and `entry-scan-label` identifier unchanged.
- [ ] "No Foods" (no foods, no search) has a Scan Label action, identifier `entry-empty-scan-label`, keeping the existing description.
- [ ] No results (same `referenceResults.isCurrent(for:)` condition as today) shows "No Results for “…”" with a Scan Label action, identifier `entry-no-results-scan-label`.
- [ ] All three set the same `scanning` state, so `CaptureSheet` and `.observes(scanning)` are reused unchanged.
- [ ] Doc comments explain why the list step has no default button.
- [ ] Verification: the app builds without warnings on the Mac VM (`scripts/mac-vm/run.sh macos -only-testing:…`).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI only; no HealthCore, schema or backup change.

## Input Dependencies
None.

## Output Artifacts
The updated `EntryForm` for task 2's UI tests.

## Implementation Notes
<details>
Follow `RecipeEditor`'s `ContentUnavailableView { Label } description: { } actions: { }` pattern. For the no-results title use `Label("No Results for “\(searchText)”", systemImage: "magnifyingglass")` and the system's "Check the spelling or try a new search." description wording.
</details>
