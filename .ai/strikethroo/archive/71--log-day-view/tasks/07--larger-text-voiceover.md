---
id: 7
group: "accessibility"
dependencies: []
status: "completed"
created: 2026-12-16
skills:
  - swiftui
  - accessibility
complexity_score: 3
execution_profile: "standard-implementation"
---
# Larger text and VoiceOver fixes in the Log

## Objective
Fix the three A18 gaps: the Log Again banner, meal headers at accessibility sizes, and star buttons' VoiceOver labels.

## Skills Required
SwiftUI layout and accessibility.

## Acceptance Criteria
- [ ] `LogAgainBanner` uses `ViewThatFits`: the current row when it fits, else the message above the buttons in a rounded rectangle.
- [ ] Saved and empty meal headers (in plan 69's shared list) put the energy under the name and time at accessibility sizes; the Meal Actions menu stays reachable.
- [ ] `FavoriteButton`'s accessibility label names the food ("Add Banana to Favourites" / "Remove Banana from Favourites") as one localised string; `Favorites.title(for:)` and the Food menu are unchanged.
- [ ] `scripts/mac-vm/run.sh build` passes with no warnings (or exit 75).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`docs/ui-text.md` rules 12 and 14.

## Input Dependencies
Plan 69 merged.

## Output Artifacts
`LogView.swift` (or the shared list), `Favorites.swift`. Screenshots come from task 8.

## Implementation Notes
<details>
Use `@Environment(\.dynamicTypeSize)` and `isAccessibilitySize` for the header switch. Existing tests find stars by `entry-star-<name>`; keep the identifier.
</details>
