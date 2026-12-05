---
id: 3
group: "app-ui"
dependencies: [2]
status: "completed"
created: 2026-12-05
skills:
  - swiftui
complexity_score: 5
---
# Photo and rating in the recipe editor, rating in the Foods row

## Objective
Let the recipe editor add, replace and remove a photo and set or clear a 1-5 star rating, saved with the recipe; show the rating in the Foods row and label a recipe's thumbnail "Recipe photo".

## Skills Required
SwiftUI on iOS and macOS.

## Acceptance Criteria
- [ ] A first "Photo and Rating" section in `RecipeEditor`: the photo or an empty state; iOS Take Photo (camera available or stub mode) and Choose from Library; macOS Choose File…, drop and paste (plus plan 20's sources if it has merged); Replace and Remove; Delete removes the focused photo on macOS.
- [ ] Photos are stored as `LabelImage.thumbnailJPEG` (512 px) when picked; nothing is written until Save; Cancel discards.
- [ ] Five star buttons; tapping the current value clears it; one adjustable VoiceOver element ("Rating, 4 of 5 stars" / "Not rated").
- [ ] `FoodRow` adds "★ 4" for rated recipes (VoiceOver "Rated 4 of 5"); `FoodThumbnail` takes its accessibility label from the caller.
- [ ] Presenters (camera, file importer) live outside the form and are read in the body (issues #34 and #56).
- [ ] No keyboard shortcut clashes; warning-free. Verified by a Mac VM or CI build.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Foods/RecipeEditor.swift`, a new `HealthTracker/Foods/RecipePhotoSection.swift`, `HealthTracker/Foods/FoodsView.swift`. Reuse plan 20's photo sources if it has merged; otherwise `ImageImport`, `CameraPicker` and `StubCamera`.

## Input Dependencies
Task 2's `RecipeStore.save` parameters and `Food.rating`.

## Output Artifacts
Editor UI with identifiers for the UI test (`recipe-photo`, `recipe-photo-*`, `recipe-rating`, `recipe-rating-star-N`).

## Implementation Notes
<details>
Keep the `FoodRow` change small (plans 17 and 31 also edit it). The stub camera returns a drawn dish photo in stub mode. Never auto-save.
</details>
