---
id: 3
group: "app-storage"
dependencies: [1]
status: "completed"
created: 2026-12-06
skills:
  - swiftui
complexity_score: 3
execution_profile: "standard-implementation"
---
# Save the panel photo from every scan path in the app

## Objective
When the app saves a food from a scan or applies a scan to an existing food, store the scan's nutrition panel at 1024 px next to the front.

## Skills Required
SwiftUI app code in `HealthTracker/Scanning`.

## Acceptance Criteria
- [ ] `ScanReviewSheet` (new food from a scan) sets `food.panelPhotoData` from `review.photos.panel` via `LabelImage.thumbnailJPEG(from:)`, as it does the front (around lines 36, 67, 84).
- [ ] `PendingScansSection` draft review (around 181/202/221) and correction (around 393–395 → `applyCorrection(thumbnailData:panelPhotoData:in:)`) pass the panel.
- [ ] `PossibleDuplicateSection` Update Existing (via `replaceLabel`) passes the panel when the scan has one.
- [ ] Recipes never set a panel (`RecipeStore.save` untouched); `BarcodeSupport` and `ScanPhotoData` keep their explicit sizes.
- [ ] `grep -rn "panelPhotoData\|thumbnailData" HealthTracker` shows every new-photo path uses `thumbnailJPEG`'s default size.
- [ ] Verification: the macOS app builds without warnings on a Mac VM (`scripts/mac-vm/run.sh macos -only-testing:HealthTrackerTests` or a build), else CI.

## Technical Requirements
All writes stay inside the existing `ModelContext.edit(undoManager:_:)` calls.

## Input Dependencies
Task 1.

## Output Artifacts
Foods saved/corrected from scans have `panelPhotoData`.

## Implementation Notes
<details>
- Check what the scan review type is: `review.photos.front` is a `CGImage?`; look for a `panel` counterpart in the same struct (`grep -rn "photos.panel\|var panel" HealthTracker Packages/LabelScanning`). Add a `panelPhoto(of:)`-like helper next to `thumbnail(of:)`, or generalise.
- Follow how `thumbnail(of:)` is threaded through `PossibleDuplicateSection` (it may receive `photo` data from its parent).
- App code can't be built on Linux; say so rather than claiming it builds.
- Commit as `feat(scanning): keep the nutrition panel photo on saved foods` with the brief's trailers.
</details>
