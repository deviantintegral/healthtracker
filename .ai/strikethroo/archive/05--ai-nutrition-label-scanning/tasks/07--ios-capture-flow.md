---
id: 7
group: "app"
dependencies: [6]
status: "completed"
created: 2026-12-03
skills:
  - swiftui
  - uikit-representables
complexity_score: 5
---
# iOS guided two-shot capture and scan entry points

## Objective
Give iOS/iPadOS a guided sheet that captures the product front, then the nutrition panel, each from the camera or the photo library, with retake and skip, and add scan entry points to the Foods toolbar and the "add FoodEntry" food picker.

## Skills Required
swiftui, uikit-representables.

## Acceptance Criteria
- [x] `CaptureSheet` with two steps (Front, Nutrition Panel). Each step offers Take Photo (system camera through a `UIImagePickerController` representable, shown only when a camera is available), Choose from Library (`PhotosPicker`), Retake and Skip. Skipping both is not allowed.
- [x] After the panel step it shows `ScanReviewSheet` with the captured images.
- [x] Entry points: a "Scan Label" toolbar button in Foods (`scan-label`) and one in `EntryForm`'s food picker (`entry-scan-label`); a Food saved from the picker's scan is then offered for the entry.
- [x] `Info.plist` has an `NSCameraUsageDescription` (via `INFOPLIST_KEY_NSCameraUsageDescription` in `project.yml`).
- [x] With `-stub-label-scanner YES`, the sheet offers a "Use Sample Photos" button (`capture-use-sample`) so the simulator UI test can reach the review without a camera.
- [x] CI builds and tests pass on the iOS Simulator.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI, PhotosUI `PhotosPicker`, UIKit `UIImagePickerController` through `UIViewControllerRepresentable` (only where SwiftUI lacks a camera API).

## Input Dependencies
Task 6 (`ScanReviewSheet`).

## Output Artifacts
iOS entry points exercised by the UI test (task 9).

## Implementation Notes
<details>
- Shared code for macOS must compile: guard UIKit pieces with `#if os(iOS)`.
- Photos stay in memory only during the scan.
- No unit tests: UI glue; covered by task 9.
</details>
