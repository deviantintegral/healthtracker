---
id: 2
group: "favourites-filter"
dependencies: []
status: "completed"
created: 2026-12-09
skills:
  - swiftui-toolbars
complexity_score: 3
execution_profile: "standard-implementation"
---
# Give the Foods Favourites Filter Its Own Toolbar Group

## Objective
In `FoodsView`, put the favourites filter in its own group after the add-food buttons (New Food, Scan Food, New Recipe, Import Recipe), separated by `ToolbarSpacer(.fixed)`, and keep it visible on iPhone while Import Recipe and New Recipe overflow first.

## Skills Required
SwiftUI toolbars.

## Acceptance Criteria
- [ ] The add buttons and the favourites toggle use the same explicit placement (`.primaryAction`): add buttons first, then `ToolbarSpacer(.fixed, placement: .primaryAction)`, then the toggle.
- [ ] The toggle keeps its label, `.toggleStyle(.button)`, help text and `foods-favorites-filter` identifier; behaviour unchanged.
- [ ] On iPhone (compact width), New Recipe and Import Recipe overflow before the favourites filter (checked with the iPhone Foods screenshot).
- [ ] `scripts/mac-vm/run.sh build` reports no warnings (or exits 75).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI `ToolbarItem(placement:)`, `ToolbarSpacer`. The system decides iOS overflow; if the filter overflows on iPhone, give New Recipe and Import Recipe a lower-priority placement in compact width only.

## Input Dependencies
Plan 54; `HealthTracker/Foods/FoodsView.swift`.

## Output Artifacts
Updated `FoodsView.swift` toolbar.

## Implementation Notes
<details>

- App code cannot be built on Linux; verify on the Mac VM (`scripts/mac-vm/run.sh build`).
- Don't change the iOS Edit button (`.topBarLeading`) or the merge bottom bar. Keep the comment on the Import Recipe menu.
- No UI test changes: tests find the toggle by identifier.
</details>
