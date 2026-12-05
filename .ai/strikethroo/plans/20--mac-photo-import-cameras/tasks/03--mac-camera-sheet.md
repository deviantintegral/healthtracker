---
id: 3
group: "mac-camera"
dependencies: []
status: "completed"
created: 2026-12-04
skills:
  - avfoundation
  - swiftui-macos
complexity_score: 6
complexity_notes: "AVFoundation capture plus permission states, with no camera hardware to test on."
---
# Mac camera sheet with camera menu

## Objective
Add a macOS camera sheet (live preview, camera menu over built-in, external and Continuity Camera devices, Take Photo, Retake or Use Photo, Cancel) and the build settings it needs, and make `StubCamera` work on both platforms with stub-only no-camera and denied states.

## Skills Required
AVFoundation capture and SwiftUI on macOS.

## Acceptance Criteria
- [ ] A Mac camera view in `HealthTracker/Scanning/` with a discovery session (built-in, external, Continuity Camera), starting on `AVCaptureDevice.systemPreferredCamera`, refreshed as cameras connect and disconnect.
- [ ] Photo at the highest resolution, never mirrored, decoded through `ImageImport.maxPixelSize`; the session stops when the sheet closes.
- [ ] Not determined, denied or restricted (Open System Settings) and no-camera states with real copy.
- [ ] `ENABLE_RESOURCE_ACCESS_CAMERA = YES` in `Config/HealthTracker.xcconfig`; `NSCameraUseContinuityCameraDeviceType` in `HealthTracker/Info.plist`.
- [ ] `StubCamera` compiles on macOS; `-stub-camera-state none|denied` (stub mode only) shows those states without AVFoundation.
- [ ] macOS and iOS builds succeed on the Mac VM with no new warnings.

## Technical Requirements
AVCaptureSession, AVCapturePhotoOutput, AVCaptureVideoPreviewLayer in an `NSViewRepresentable`, AVCaptureDevice.DiscoverySession.

## Input Dependencies
None.

## Output Artifacts
The Mac camera view, an updated `CameraPicker.swift`, and the xcconfig and Info.plist changes; used by task 4.

## Implementation Notes
<details>
No automated test for the AVFoundation code (framework behaviour, no hardware). Keep the camera reusable by plan 19: it takes an `onFinish: (CGImage?) -> Void` like `CameraPicker`.
</details>
