---
id: 1
group: "mac-camera"
dependencies: []
status: "completed"
created: 2026-12-05
skills:
  - avfoundation-vision
  - swift-concurrency
complexity_score: 6
complexity_notes: "AVFoundation video data output, Vision on frames and Swift 6 strict concurrency in shared camera code; kept to the camera, the stub and the reader, with the sheet in task 2."
execution_profile: "demanding"
---
# Barcode mode for the Mac camera and the stub camera

## Objective
Give plan 20's `MacCamera` and `StubCamera` a barcode mode that reads EAN-13, EAN-8 and UPC-E barcodes live and closes with the barcode and a front photo, share the observation-to-GTIN mapping in `BarcodeReader`, and generalise the denied message. Photo mode must behave exactly as today.

## Skills Required
AVFoundation capture on macOS with Vision barcode detection; Swift 6 strict concurrency (queues, `@unchecked Sendable`, `@MainActor` models).

## Acceptance Criteria
- [ ] `MacCamera(onFinish:)` (photo mode) keeps its behaviour, signature and identifiers; Scan Label and `RecipeEditor` compile unchanged.
- [ ] A new barcode-mode initialiser, for example `MacCamera(onBarcode: (ScannedBarcode?) -> Void)`, reports `ScannedBarcode(gtin:photo:)` once, or `nil` on Cancel.
- [ ] `AVCaptureVideoDataOutput` is added to the session only in barcode mode (`grep -n 'AVCaptureVideoDataOutput' HealthTracker/Scanning/MacCamera.swift` shows it guarded by the mode).
- [ ] `BarcodeReader` holds the one observation-to-GTIN mapping, used by the still-photo reader and the live reader.
- [ ] `StubCamera` has a barcode mode (simulated detection, and a scanning state with `-stub-camera-barcode none`), and `StubCamera.hasCamera` returns false for `-stub-camera-state absent`.
- [ ] `CameraUnavailableView`'s denied text reads "To scan barcodes and take photos of labels, allow HealthTracker to use the camera in System Settings > Privacy & Security > Camera."
- [ ] Builds without warnings for macOS and iOS: `scripts/mac-vm/run.sh sh xcodebuild build -project HealthTracker.xcodeproj -scheme HealthTracker -destination 'platform=macOS' CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM=""` (after `xcodegen generate` on the VM; see `docs/mac-vm.md` for what the presets already do) exits 0 with no `warning:` lines from these files. Exit 75 means no VM: say so, don't treat it as a pass.

## Technical Requirements
- Files: `HealthTracker/Scanning/MacCamera.swift`, `HealthTracker/Scanning/StubCamera.swift`, `HealthTracker/Scanning/BarcodeSupport.swift`.
- Swift 6 language mode, no default actor isolation, warnings are errors in CI.
- No new dependencies, entitlements or Info.plist keys.

## Input Dependencies
None. Read the plan (`plan-39--mac-barcode-camera.md`, sections "Barcode Mode in the Mac Camera" and "Stub Mode") first.

## Output Artifacts
- `ScannedBarcode` (a `struct` with `let gtin: GTIN` and `let photo: CGImage`), defined where both cameras and the sheet can see it (for example `BarcodeSupport.swift`, which already imports HealthCore).
- `MacCamera(onBarcode:)` (macOS), `StubCamera(barcodePhoto:onBarcode:)` (or equivalent), `StubCamera.hasCamera`.
- Accessibility identifiers task 2's UI tests use: `camera-barcode-scanning` on the "Point the camera at the barcode." text in both the real and stub camera's barcode mode, `camera-barcode-found` on the "Barcode found" state, and the existing `camera-cancel`, `camera-preview`, `camera-none`, `camera-denied`.

## Implementation Notes
No new unit test: the live path needs a camera, and the GTIN rules are already tested in HealthCore. Task 2's UI tests cover the stub flow. Test philosophy for this plan: "write a few tests, mostly integration"; test custom logic and critical flows, not framework behaviour or trivial code.

<details>
<summary>Detailed guidance</summary>

**BarcodeReader (BarcodeSupport.swift)**
- Add one mapping both readers use, for example:
  ```swift
  /// The barcodes a reader looks for: retail EAN and UPC codes.
  static let symbologies: [BarcodeSymbology] = [.ean13, .ean8, .upce]
  /// The first observation that makes a valid GTIN (check digit included).
  static func gtin(in observations: [BarcodeObservation]) -> GTIN?
  ```
  `gtin(in image:)` uses both (keep its stub early return). Keep `symbology(_ VNBarcodeSymbology)` because iOS's `LiveBarcodeScanner` uses it.
- These helpers must be `nonisolated`-callable from the camera's video queue: don't mark them `@MainActor` (only `gtin(in image:)` is). `BarcodeObservation` is a Sendable struct from the new Vision API.
- In the live reader, run the request synchronously on the video queue. With the new API, `DetectBarcodesRequest.perform(on: CVPixelBuffer)` is async; to stay on the video queue without sending a non-Sendable `CVPixelBuffer` across tasks, prefer converting the frame to a `CGImage` first (`CIImage(cvPixelBuffer:)` + a reused `CIContext().createCGImage(_:from:)`; `CGImage` is Sendable) and then call an async helper, or use `VNDetectBarcodesRequest` with `VNImageRequestHandler(cvPixelBuffer:options:)` synchronously and map `VNBarcodeObservation` through a shared `(payload, GTIN.Symbology)` mapping. Either is fine as long as there is **one** place that turns (payload, symbology) into a `GTIN`, used by both readers, and the code is warning-free under Swift 6. Recommended: add `static func gtin(payload: String?, symbology: GTIN.Symbology) -> GTIN?` as the single mapping, with thin `gtin(in: [BarcodeObservation])` and `gtin(in: [VNBarcodeObservation])` wrappers.

**MacCamera.swift**
- Keep `init(onFinish:)` as photo mode. Add `init(onBarcode:)`. Store a private mode enum. The model becomes `MacCameraModel(readsBarcodes: Bool)`; with `@State private var camera: MacCameraModel` initialised in each `init` via `_camera = State(initialValue: …)`.
- Model state: add `case found` (barcode read, taking the still). Add `private(set) var scanned: ScannedBarcode?` (or similar) that the view watches with `.onChange` (for example of `camera.scanned?.gtin`) to call `onBarcode` once.
- `devicesChanged`: while `.found`, leave the session alone (like `isCaptured`). Switching cameras mid-scan keeps reading (the video output stays on the session).
- CaptureController: add `private let videoOutput = AVCaptureVideoDataOutput()` and a separate `videoQueue`. `readsBarcodes` is passed at init. In `use(_:)`, only when `readsBarcodes`: add the video output if not present (`alwaysDiscardsLateVideoFrames = true`, `setSampleBufferDelegate(self, queue: videoQueue)`), and unmirror its connection like the photo output's (`automaticallyAdjustsVideoMirroring = false`, `isVideoMirrored = false`; a mirrored barcode doesn't read).
- Conform to `AVCaptureVideoDataOutputSampleBufferDelegate`. In `captureOutput(_:didOutput:from:)` (video queue): return if already found or if under ~0.25 s since the last read (a few frames a second; only one at a time since the delegate is serial and reading is synchronous). Read the frame; on the first valid GTIN set `found = true` and call a `@Sendable (GTIN, CGImage) -> Void` handler with the GTIN and the frame as a `CGImage`. State touched only on `videoQueue`. Set the handler from the model (for example `controller.onBarcode = { gtin, frame in Task { @MainActor in model?.barcodeFound(gtin, frame) } }` with a weak model).
- Model `barcodeFound(gtin, frame)`: guard state is live; `state = .found`; `controller.capture { data in … }` (reuse the existing photo capture; it already uses the largest photo size). On completion, `controller.pause()`, `scanned = ScannedBarcode(gtin: gtin, photo: data.flatMap(ImageImport.image(from:)) ?? frame)`. Note `capture` today guards `case .previewing`; write a separate path rather than loosening it. The existing completion may be called twice (didFinishProcessingPhoto then didFinishCaptureFor sets nil): only take the first call.
- `stop()` also stops reading (clear the handler / set found).
- Barcode-mode UI: navigation title "Scan Barcode"; the preview with an overlay or bottom bar "Point the camera at the barcode." (`.accessibilityIdentifier("camera-barcode-scanning")`); in `.found`, a `ProgressView` labelled "Barcode found" (`camera-barcode-found`) over the frozen preview. No Take Photo, Retake or Use Photo in barcode mode. Cancel (Escape via `.cancellationAction`) calls `onBarcode(nil)`. The camera menu stays (hide it in `.found`).
- Update the type's doc comment to describe both modes.
- `MacCamera.hasCamera` unchanged.

**StubCamera.swift**
- `CameraUnavailableView` denied text → "To scan barcodes and take photos of labels, allow HealthTracker to use the camera in System Settings > Privacy & Security > Camera."
- Keep `StubCamera(photo:onFinish:)` unchanged. Add a barcode mode, for example `init(barcodePhoto: CGImage?, onBarcode: @escaping (ScannedBarcode?) -> Void)` with a private mode enum. It honours `-stub-camera-state none|denied` as photo mode does. Otherwise it shows the photo with "Point the camera at the barcode." (`camera-barcode-scanning`), title "Scan Barcode", only Cancel in the toolbar, and in a `.task` waits about one second (so the sheet finishes presenting; `try? await Task.sleep(for: .seconds(1))`) and then calls `onBarcode(ScannedBarcode(gtin: UITestSeed.sampleBarcode, photo: barcodePhoto))` — unless `UserDefaults.standard.string(forKey: "stub-camera-barcode") == "none"` (launch argument `-stub-camera-barcode none`), which keeps it scanning. If `barcodePhoto` is nil, report nothing.
- `static var hasCamera: Bool`: false when `-stub-camera-state absent`, so stub-mode screenshots can show a sheet without camera buttons. Document it next to `stateKey`.
- StubCamera is compiled for iOS too; keep it building there (it needs `import HealthCore` for `GTIN` if `ScannedBarcode` is referenced).
- `UITestSeed.sampleBarcode` lives in `HealthTracker/App/UITestSeed+Barcodes.swift` and already honours `-sample-barcode`.

**Verify** on the Mac VM before marking complete. A build that compiles both platforms: `scripts/mac-vm/run.sh sh …` runs a command in the synced checkout; check `docs/mac-vm.md` and `scripts/mac-vm/` for how presets run `xcodegen` and `xcodebuild`, and use the same flags with `build` or `build-for-testing`. Read the output for `warning:` and `error:`. Commit nothing; the orchestrator commits per phase.
</details>
