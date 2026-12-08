---
id: 1
group: "scan-label-background"
dependencies: []
status: "completed"
created: 2026-12-08
skills:
  - swiftui
  - swiftdata
complexity_score: 5
execution_profile: "standard-implementation"
---
# Queue Scan Label from Foods and reveal the waiting scan

## Objective
Make Read Label in `CaptureSheet` queue a `PendingScan` (no barcode) and close the sheet when presented from Foods, keep Add Food's read-now path unchanged, skip plan 56's early work when queueing, and make the presenting Foods list show and scroll to the new scan.

## Skills Required
SwiftUI (iOS and macOS) and SwiftData through HealthStore's helpers.

## Acceptance Criteria
- [ ] `CaptureSheet` takes an explicit, required read behaviour from its presenter (no default): FoodsView's `.scan` sheet passes the background/queue behaviour, `EntryForm` (Add Food) passes read-now.
- [ ] In queue mode, Read Label (and the stub-only "Use Sample Photos" button, which sets the sample photos and then does exactly what Read Label does) runs one `modelContext.edit(undoManager:)` that calls `PendingScan.queue(deviceID: ScanDevice.id, barcode: nil, frontPhotoData: ScanPhotoData.jpeg(photos.front), panelPhotoData: ScanPhotoData.jpeg(photos.panel), in: modelContext)`, then `PendingScanRunner.shared?.runWaitingScans()`, hands the scan's `persistentModelID` back to the presenter, and dismisses. It never shows `ScanReviewSheet`.
- [ ] In queue mode, the sheet never calls `LabelScanService.prepareScan()` or `LabelScanService.update(_:with:)`. In read-now mode, behaviour is unchanged.
- [ ] In queue mode with `LabelScanService.unavailableReason != nil` (Apple Intelligence off; `-stub-apple-intelligence-off YES` in UI tests), the sheet still queues and shows a notice section like `BarcodeCaptureSheet.intelligenceNotice` ("<reason.message> The photos will wait in To Review.", Open Settings link on iOS when `reason.canOpenSettings`), accessibility identifier `capture-intelligence-notice`.
- [ ] FoodsView, on receiving the queued scan's ID: if `isSearching` or `favoritesOnly` (either hides To Review), clears `searchText` (and dismisses the iOS search field, e.g. via `.searchable(text:isPresented:)`) and sets `favoritesOnly = false`; then scrolls its List to that scan's row once the `@Query` contains it. It does not change `selection`. Only this FoodsView instance (the window that presented the sheet) changes.
- [ ] macOS File > New Food from Photos…, drop and paste on Foods still open the same `.scan` sheet and so queue too.
- [ ] No compiler warnings (CI fails on any). No changes to HealthStore, HealthCore, schemas or backup.
- [ ] The app builds on a Mac VM (`scripts/mac-vm/run.sh`, see `docs/mac-vm.md`) for macOS and iOS, or, on exit status 75 (no VM), this is reported as unverified for CI.

## Technical Requirements
- Files: `HealthTracker/Scanning/CaptureSheet.swift`, `HealthTracker/Foods/FoodsView.swift`, `HealthTracker/Log/EntryForm.swift` (call site only).
- Pattern to mirror: `BarcodeCaptureSheet.queueDraft(barcode:)` and `intelligenceNotice` in `HealthTracker/Scanning/BarcodeCaptureSheet.swift`.
- CLAUDE.md rules: user edits through `ModelContext.edit(undoManager:_:)`; the macOS `.observes` rule (issue #34) for any new presentation state; warning-free code.

## Input Dependencies
None.

## Output Artifacts
Queue mode in `CaptureSheet`, the Foods reveal and scroll, and the `capture-intelligence-notice` identifier, used by task 2's UI tests.

## Implementation Notes
<details>
- Suggested API: `enum ReadLabel { case now, inBackground }` as a stored property without a default (e.g. `let reads: ReadLabel`) on `CaptureSheet`, plus `var onQueue: ((PersistentIdentifier) -> Void)?`. Call sites must pass `reads` explicitly.
- `CaptureSheet` needs `@Environment(\.modelContext) private var modelContext` to queue.
- `.onAppear` currently prepares the scan; guard it with `reads == .now`. Same for `.onChange(of: photoIdentities)`.
- Route every Read Label action (iOS `confirmButton` `.panel` case, which keeps its "Skip"/"Read Label" title logic; macOS `confirmButton`; "Use Sample Photos") through one `readLabel()` that sets `reviewing = true` for `.now` or queues for `.inBackground`.
- FoodsView `.scan` case: `CaptureSheet(reads: .inBackground, initialImages: …, choosesFiles: …, undoManager: undoManager, onQueue: { id in reveal(id) })`. The `onChoose` closure is no longer reachable there; drop it.
- Reveal: `@State private var revealedScan: PersistentIdentifier?`. In `reveal`, clear the filter and search, set `revealedScan = id`. Wrap the List in `ScrollViewReader`, give each `PendingScanRow` `.id(FoodListItem.pendingScan(scan.persistentModelID))`, and in `.onChange(of: shownScans.map(\.persistentModelID))` and `.onChange(of: revealedScan)`: if `revealedScan` is in `shownScans`, `withAnimation { proxy.scrollTo(FoodListItem.pendingScan(id), anchor: .top) }`, then set `revealedScan = nil`.
- If `.searchable` has no `isPresented` binding, add `@State private var searchPresented = false` and `.searchable(text: $searchText, isPresented: $searchPresented, prompt: "Search Foods")`, and set it false in `reveal`.
- No new HealthCore test is warranted (no new rule there); task 2's UI tests cover the behaviour. State that per PRE_TASK_EXECUTION.
- The app can't build on Linux. Use `scripts/mac-vm/run.sh` (read `docs/mac-vm.md` for the build or `sh` form). Exit status 75 means no VM: report it, don't treat it as failure.
</details>
