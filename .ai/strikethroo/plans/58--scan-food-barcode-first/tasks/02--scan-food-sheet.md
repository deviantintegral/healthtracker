---
id: 2
group: "scan-food-sheet"
dependencies: []
status: "completed"
created: 2026-12-08
skills:
  - swiftui
  - swiftdata
complexity_score: 6
complexity_notes: "Merges two existing sheets; kept as one task because the photo step can't be shared without touching both. Entry points are split out to task 3."
execution_profile: "demanding"
---
# One barcode-first Scan Food sheet

## Objective
Turn `BarcodeCaptureSheet` into Scan Food: add Skip on the barcode step, give it one shared front/panel photo step (taking over what `CaptureSheet` does), and support both of plan 57's read modes (Foods queues and reveals; Add Food reads right away with plan 56's early work, then the review).

## Skills Required
SwiftUI on iOS and macOS; SwiftData through HealthStore helpers.

## Acceptance Criteria
- [x] The sheet (rename `BarcodeCaptureSheet` to e.g. `ScanFoodSheet`, title "Scan Food" on the barcode step) keeps its own-food, found (Save / Check Label) and unknown-barcode paths unchanged.
- [x] The barcode step has a Skip button (identifier `scan-skip`) that goes to the photo step with no barcode.
- [x] One photo-step implementation is used (iOS guided Front then Panel steps with camera / Photos; Mac slots with Choose File…, Choose from Photos…, Take Photo…, Replace, Remove, Swap, drop, paste, Import from iPhone), with the issue #56 single-presenter rules and the issue #34 `.observes` reads kept. Code duplicated between the two sheets is removed.
- [x] The presenter must choose the read mode explicitly (no default), as `CaptureSheet.reads` does: `.inBackground` (Foods) — the photo step's button queues through `PendingScan.queue` (with the scanned barcode if any) inside `modelContext.edit(undoManager:)`, runs `PendingScanRunner`, calls `onQueue(id)` and dismisses; `.now` (Add Food) — the photo step's button reads right away into `ScanReviewSheet`, with plan 56's `PreparedLabelScan` prepared on entering the photo step and updated per photo, and there is no Read Later. The scanned barcode (if any) goes onto the draft.
- [x] The Apple Intelligence notice shows on the photo step in `.inBackground` mode (as both sheets do today; keep the `capture-intelligence-notice` / `barcode-intelligence-notice` behaviour under one identifier, and tell task 5 which).
- [x] Stub-only buttons (Use Sample Barcode, Use Unknown Barcode, Use Sample Photos) keep working, so UI tests can drive every path.
- [x] Existing call sites compile: update `FoodsView` (`.barcode` and `.scan` cases both open Scan Food for now, `.scan` passing its initial images and `choosesFiles`) and `EntryForm` minimally; task 3 reworks the entry points. `CaptureSheet.swift` may stay until task 3 deletes it, but nothing may depend on it at the end of task 3.
- [x] macOS and iPhone builds succeed with no warnings on a Mac VM (`scripts/mac-vm/run.sh build`); exit 75 = no VM, report it.

## Technical Requirements
`HealthTracker/Scanning/BarcodeCaptureSheet.swift`, `CaptureSheet.swift`, `PhotoSlotSection.swift`, `ScanReviewSheet.swift`, `HealthTracker/Foods/FoodsView.swift`, `HealthTracker/Log/EntryForm.swift`. CLAUDE.md: undo via `ModelContext.edit(undoManager:_:)`, no auto-saved AI output, warning-free.

## Input Dependencies
None.

## Output Artifacts
The Scan Food sheet with `reads`, `onQueue`, `onChoose`, initial images and file-panel options, used by tasks 3 and 4.

## Implementation Notes
<details>
- Read plan 58 (`.ai/strikethroo/plans/58--scan-food-barcode-first/plan-58--scan-food-barcode-first.md`) in full, and plan 57's archived plan for how `CaptureSheet.reads` works (`git log -p -1 932e9de -- HealthTracker` shows plan 57's code).
- Don't change barcode-in-photo behaviour after Skip (task 4) or entry points/menus (task 3). Task 6 edits README/CLAUDE.md in parallel; don't touch them.
- No new HealthCore test is needed (no new rule); UI tests come in task 5. Existing UI tests that use Scan Label or Scan Barcode identifiers may break; that's expected and fixed in task 5 — but keep identifiers stable where you can.
- Report the final public API (init parameters, identifiers) precisely; later tasks build on it.
</details>

## Execution Notes

- Sheet: `ScanFoodSheet` (`HealthTracker/Scanning/ScanFoodSheet.swift`, renamed from `BarcodeCaptureSheet.swift`). Init (memberwise): `reads: ScanFoodSheet.ReadLabel` (`.now` / `.inBackground`, required), `initialImages: [CGImage] = []`, `choosesFiles = false`, `undoManager: UndoManager?`, `onChoose: ((Food) -> Void)?`, `onQueue: ((PersistentIdentifier) -> Void)?`.
- Steps: barcode ("Scan Food"), found ("Check the Label"), photos ("Scan Label"). Initial and dropped/pasted/chosen photos at the barcode step are checked for a barcode (first image); none moves to the photo step with the photos placed in the slots and shows `barcode-not-found`.
- `.now`: `PreparedLabelScan` is made on entering the photo step and updated per photo; Read Label shows `ScanReviewSheet(photos:preparedScan:barcode:undoManager:onChoose:)`, which puts the barcode on the draft. `.inBackground`: `PendingScan.queue` with the barcode, `PendingScanRunner`, `onQueue(id)`, dismiss.
- `CaptureSheet.swift` deleted already (nothing used it after this task).
- Identifiers: added `scan-skip`; removed `barcode-save-waiting` (replaced by Skip), `barcode-read-later` → `capture-read`, `barcode-intelligence-notice` → `capture-intelligence-notice` (one identifier, found and photo steps), Mac photo-step slots `barcode-front-*`/`barcode-panel-*` → `capture-front-*`/`capture-panel-*` (found step's panel slot keeps `barcode-panel-*`), photo-step `barcode-use-sample-photos` → `capture-use-sample` (fills and reads; found step keeps `barcode-use-sample-photos`, panel only), iOS photo-step `barcode-camera-<slot>`/`barcode-library-<slot>`/`barcode-remove-<slot>` → `capture-camera`/`capture-library`/`capture-retake` (found step keeps `barcode-*-panel`). Cancel is `capture-cancel` on every step. Mac's "Add from Photos Instead" button removed (Skip replaces it).
