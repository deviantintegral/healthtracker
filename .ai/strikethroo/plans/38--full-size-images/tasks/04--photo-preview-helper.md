---
id: 4
group: "viewer"
dependencies: []
status: "completed"
created: 2026-12-06
skills:
  - swiftui
  - swift-testing
complexity_score: 5
execution_profile: "standard-implementation"
---
# Photo preview helper and Quick Look modifier

## Objective
A small app-target helper that writes titled photos to temporary JPEG files for Quick Look, and a view modifier that presents them with `quickLookPreview(_:in:)`, empties the folder when it closes, and shows "The photo couldn't be opened." on failure.

## Skills Required
SwiftUI, ImageIO, XCTest/Swift Testing in `HealthTrackerTests`.

## Acceptance Criteria
- [ ] New `HealthTracker/Photos/PhotoPreview.swift` (or similar; the folder must be included by `project.yml`'s sources, check): a `PreviewPhoto` value (title + source: JPEG `Data` or `CGImage`), a `PhotoPreviewFiles` helper that empties one fixed app-owned folder in `FileManager.default.temporaryDirectory` (e.g. `PhotoPreview`), writes each photo as `<safe title>.jpg` (CGImage encoded at quality 0.9 at its own size, off the main actor), and returns the URLs plus the first one; and a `clear()` that empties the folder.
- [ ] File names: the food's name made safe ("Oats / bran" → no `/` or `:`; trimmed; empty → "Photo"), "<name> – Front" and "<name> – Nutrition Panel" when there are two photos, the name alone for one; scan photos are "Front"/"Nutrition Panel". Titles are localized (`String(localized:)`).
- [ ] A view modifier, e.g. `.photoPreview(_ request: Binding<PhotoPreviewRequest?>)`, that on a request writes the files, sets the `quickLookPreview` selection and items, clears the folder when the preview closes (selection becomes nil), and presents an alert "The photo couldn't be opened." with OK when decoding/writing fails.
- [ ] A `HealthTrackerTests` unit test: writes titled files, empties the folder before the next preview and on clear, and makes "Oats / bran" safe.
- [ ] Verification: on a Mac VM, `scripts/mac-vm/run.sh macos -only-testing:HealthTrackerTests/<NewTestClass>` passes with no build warnings (exit 75 → CI).

## Technical Requirements
SwiftUI `quickLookPreview(_ selection: Binding<URL?>, in items: some Collection<URL>)` exists on iOS and macOS. No new dependency. Encode CGImage via `CGImageDestination` (ImageIO, UniformTypeIdentifiers `.jpeg`). No UIKit/AppKit needed.

## Input Dependencies
None.

## Output Artifacts
`PreviewPhoto`, `PhotoPreviewFiles`, the `.photoPreview` modifier, used by task 5.

## Implementation Notes
<details>
- Look for an existing JPEG encoder in `Packages/LabelScanning` (`LabelImage.thumbnailJPEG(from:longestSide:quality:)`); you can use it with `longestSide: max(width,height)` and quality 0.9 instead of writing a new encoder — the app already imports LabelScanning.
- Keep the request type simple, e.g. `struct PhotoPreviewRequest: Identifiable, Equatable { let id = UUID(); var photos: [PreviewPhoto]; var initialIndex: Int }`. `PreviewPhoto` needs `Sendable` for off-main encoding (CGImage is Sendable on current SDKs; check warnings).
- On macOS, `quickLookPreview` opens the shared QLPreviewPanel; on iOS it's a full-screen sheet.
- Strict concurrency: the project builds with warnings as errors. Mark the file writer `nonisolated` / run it in `Task.detached` and hop back with results.
- Check `project.yml` for how `HealthTracker` sources are included (usually the whole folder) and whether tests need a new file listed.
- Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases; do not test framework functionality, trivial getters/setters or obvious code. Combine related scenarios.
- Commit as `feat(photos): add a Quick Look photo preview helper` with the brief's trailers.
</details>
