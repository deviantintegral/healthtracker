---
id: 39
summary: "Give the Mac Scan Barcode sheet the same Take Photo… camera option as Scan Label, for the barcode photo and for the front and panel photos, reusing plan 20's Mac camera"
created: 2026-12-05
---

# Plan: Mac Camera for Scan Barcode

## Original Work Order

> **#165: macOS Scan Barcode is missing the camera option**
>
> It should be the same as scanning a label.

## Plan Clarifications

The user was not available. This plan was written and refined autonomously, so the approval gate was skipped. Each row gives its source. The "Open — needs user" row is a decision only the user can make. The plan follows its recommended default until they answer.

| Question | Answer |
| --- | --- |
| What does "the same as scanning a label" mean on the Mac? | Auto-resolved, from `CaptureSheet.swift`, `PhotoSlotSection.swift` and `BarcodeCaptureSheet.swift`. Since plan 20, Mac Scan Label gives each photo slot Choose File…, Choose from Photos… and Take Photo… (`PhotoSlotSection`), with one camera sheet (`MacCamera`) presented outside the form. Mac Scan Barcode has no camera anywhere: its barcode step offers Choose File… and Choose from Photos…, and its Front and Nutrition Panel slots offer Choose File… and Choose from Library. The barcode sheet gets Take Photo… everywhere it asks for a photo, through the same camera sheet and slot buttons. |
| **Open — needs user**: How does the Mac camera read the barcode? | Options: **(A, recommended)** Take a photo, then read it. Take Photo… opens the existing camera sheet; the user takes the photo and chooses Use Photo, and the sheet reads the barcode from it with `BarcodeReader`, as it already does for an opened or dropped photo. The photo is kept as the front photo. This is the same as Scan Label, reuses `MacCamera` unchanged, and needs no new camera code. A blurry webcam photo shows "No barcode was found in that photo." and the user takes another. **(B)** Read the barcode live from the preview, as iOS does: the camera sheet looks for a barcode in each video frame and closes by itself when it finds one. Faster to use, but it adds a second camera mode (video frames and Vision in real time) that can only be checked on a real Mac, and the front photo would need a separate still. **(C)** A now, and open an issue for B as a follow-up. The plan follows A until the user answers. |
| Do the Front and Nutrition Panel slots change too? | Auto-resolved, from the work order ("the same as scanning a label"). Yes. On the Mac, the barcode sheet's slots use `PhotoSlotSection`: empty, Choose File…, Choose from Photos… and Take Photo…; with a photo, Replace (the same three) and Remove. This replaces the sheet's own Mac slot buttons, so the two sheets look and behave the same. |
| Which camera, and what about Continuity Camera? | Auto-resolved, from plan 20 and `MacCamera.swift`. The same camera sheet: the system's preferred camera first (a nearby iPhone with Continuity Camera when there is one), a menu of every camera, Take Photo, Retake or Use Photo, and the no-camera and denied states. Nothing about the camera itself changes. |
| When is Take Photo… shown? | Auto-resolved, from `CaptureSheet`. When `MacCamera.hasCamera` is true or in stub mode, checked once when the sheet opens, as Scan Label does. Otherwise it is hidden and the intro says how to get a camera. |
| What do the file panel and Photos picker do now? (refinement) | Assumption: as in Scan Label after plan 20, one single-file panel, one Photos picker and one camera sheet serve the barcode step and both slots, remembering which one asked. The barcode step's panel already uses only the first of several chosen files, so single selection loses nothing. Unreadable files and Photos items show the slot's message, as in Scan Label. Drop, paste and File > Import from iPhone or iPad stay on the whole sheet, with today's rules. |
| Does File > New Food from Barcode Photo… (⌥⌘O) change? | Assumption: no. It still opens the sheet with the file panel open for the barcode photo. Its title and shortcut stay. |
| How do UI tests on CI take a barcode photo? (refinement) | Assumption: CI's Macs have no camera, and `BarcodeReader` finds nothing in stub mode. In stub mode, a photo from the stub camera at the barcode step is treated as showing `UITestSeed.sampleBarcode` (so `-sample-barcode` still picks the product), and a stub-only launch argument makes it find nothing, for the not-found state. The slots' stub camera returns the sample front or panel photo, as in Scan Label. |
| Does the camera's denied message fit barcodes? (refinement) | Assumption: it says "To take photos of labels, …". It is shared, so it becomes "To take photos of labels and barcodes, …". The no-camera message is already general. |
| Does iOS change? | Auto-resolved: no. iOS scans live with `DataScannerViewController` and already has Take Photo in each slot. |
| Are new entitlements or Info.plist keys needed? | Auto-resolved, from `Config/HealthTracker.xcconfig` and `HealthTracker/Info.plist`. No. Plan 20 added `ENABLE_RESOURCE_ACCESS_CAMERA = YES` and `NSCameraUseContinuityCameraDeviceType`. |
| Backwards compatibility? | Auto-resolved: none needed. No data, schema, backup, sync or settings change. Only the Mac sheet's buttons change. |
| Is #166 ("Remove the No barcode button") part of this plan? | Auto-resolved: no. It is a separate bug about the barcode step's toolbar, and it touches the same sheet. See Notes. |
| How is the real camera checked? | Auto-resolved, from the "Mac blockers" practice and #136. CI and the Mac VMs have no camera, so the real path is unverified. The barcode checks are added to #136 (real-Mac camera checks from plan 20) as a comment, so there is one list. |

## Executive Summary

On the Mac, Scan Label can take photos with any camera the Mac can see, but Scan Barcode can't: the user has to take a photo elsewhere and open, drop or paste it. This plan adds Take Photo… to the barcode sheet, at the barcode step and in its Front and Nutrition Panel slots, using plan 20's camera sheet and slot buttons unchanged.

At the barcode step, Take Photo… opens the camera, and the photo is read for a barcode exactly as an opened photo is today, and kept as the front photo (Open row; the recommended default). The slots switch to Scan Label's `PhotoSlotSection`, so both sheets offer the same three sources and the same Replace and Remove.

All of the change is in the app target, mostly `BarcodeCaptureSheet.swift`, on macOS only. iOS is unchanged. CI covers it with the stub camera; the real camera can only be checked on a real Mac.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The Mac barcode step offers Choose File… and Choose from Photos…, and says to take the photo with an iPhone through File > Import from iPhone | It also offers Take Photo…, and the intro mentions the camera | #165 |
| The barcode sheet's Mac slots offer Choose File… and Choose from Library, and Remove when filled | They use `PhotoSlotSection`: Choose File…, Choose from Photos…, Take Photo…, then Replace and Remove | "The same as scanning a label" |
| The barcode sheet's file panel allows several files | One single-file panel, Photos picker and camera serve the barcode step and both slots | Matches Scan Label after plan 20 |
| In stub mode, the barcode step reaches a product only through Use Sample Barcode | The stub camera's photo at the barcode step also finds the sample barcode | UI tests and screenshots on CI |

### Background

- `BarcodeCaptureSheet` has three steps: `barcode` (waiting for a barcode), `found(product)` (a bundled product, with an optional panel photo to check it) and `photos(gtin)` (front and panel photos for an unknown barcode). On the Mac, a photo added at the barcode step is read with `BarcodeReader.gtin(in:)` and kept as the front photo. If no barcode is found, the sheet shows "No barcode was found in that photo." with Add from Photos Instead.
- Plan 20 built `MacCamera` (AVFoundation: live preview, camera menu, Continuity Camera, permission states), `StubCamera` for both platforms with `-stub-camera-state none|denied`, `PhotoSlotSection`, and the rule that the camera is presented once from outside the form and its photo added in `onDismiss` (#56/#57).
- The sheet opens from the Foods toolbar, from Log > Add Food > Scan Barcode (`EntryForm`), and from File > New Food from Barcode Photo… (⌥⌘O).
- #136 lists what plan 20 left for a real Mac: live preview, camera menu, Continuity Camera, permission prompt and denied state, unmirrored photos.

## Architectural Approach

```mermaid
graph LR
  subgraph Sheet["BarcodeCaptureSheet (macOS)"]
    Step[Barcode step<br/>Choose File… · Photos… · Take Photo…]
    Front[Front slot<br/>PhotoSlotSection]
    Panel[Panel slot<br/>PhotoSlotSection]
    Drop[Whole sheet: drop · paste · Import from iPhone]
  end
  Target[One file panel, Photos picker, camera<br/>remember who asked]
  Cam[MacCamera<br/>unchanged]
  Stub[StubCamera<br/>stub mode]
  Read[BarcodeReader<br/>photo → barcode, kept as front]
  Slots[Fill that slot]

  Step & Front & Panel --> Target
  Target --> Cam
  Cam -. stub mode .-> Stub
  Cam & Stub --> Read & Slots
  Drop --> Read & Slots
  Read --> Found[found / photos step<br/>unchanged]
```

### Barcode Step: Take Photo…

**Objective**: Read a barcode with the Mac's camera, as #165 asks.

- The barcode step's buttons become Choose File…, Choose from Photos… and, when a camera is connected or in stub mode, Take Photo… (accessibility identifier `barcode-take-photo`, VoiceOver label "Take a photo of the barcode with a camera").
- Take Photo… presents the camera sheet. A photo it returns goes through the same path as an opened file: `BarcodeReader` reads it, a barcode moves on to the user's own food, the found step or the photos step, and the photo is kept as the front photo. No barcode keeps today's not-found message and Add from Photos Instead; Take Photo… stays, so the user can try again.
- The intro names the camera when there is one ("…choose it from a folder or Photos, or take it with a camera or your iPhone…"), and otherwise says to connect a camera or bring an iPhone close and open Scan Barcode again, as Scan Label's intro does.

### Photo Slots: The Same as Scan Label

**Objective**: Give the barcode sheet's Front and Nutrition Panel photos the same buttons as Scan Label's.

- On the Mac, the found step's Nutrition Panel slot and the photos step's Front and Nutrition Panel slots use `PhotoSlotSection`, with identifiers `barcode-front-…` and `barcode-panel-…` and the same VoiceOver names as Scan Label ("front photo", "nutrition panel photo").
- A photo from a slot's button replaces that slot. Drop and paste keep today's barcode-sheet rules (`add(_:to:)`), which already fill empty slots in order.
- The iOS slots are unchanged.

### One Set of Presenters

**Objective**: Present the file panel, Photos picker and camera once, outside the form (#56/#57), for the barcode step and both slots.

- The sheet keeps which control asked (the barcode step, the front or the panel), as `CaptureSheet` does with `targetSlot`, and routes the result there.
- The file panel takes one file. A file or Photos item that can't be read shows the slot's message ("This file isn't a photo HealthTracker can read."), or for the barcode step the same text in the step.
- The Mac presents the camera with `.sheet(…, onDismiss:)`, and the photo is added once the camera has closed. `canTakePhoto` is set from `MacCamera.hasCamera` when the sheet opens, except in stub mode.

### Stub Mode

**Objective**: Cover the flow on CI, whose Macs have no camera.

- In stub mode, Take Photo… presents `StubCamera` (and honours `-stub-camera-state`). At the barcode step, its photo is treated as showing `UITestSeed.sampleBarcode`. A stub-only launch argument makes it show no barcode, for the not-found state. In the slots, it returns the sample front or panel photo.
- The camera's denied message changes to "To take photos of labels and barcodes, …" for both sheets.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Webcam photos may be too blurry for Vision to read a barcode**: many built-in and USB webcams have fixed focus and work best at arm's length.
    - **Mitigation**: the user sees the photo before Use Photo and can retake; a miss shows the not-found message with Take Photo… still there; Continuity Camera (an iPhone, which focuses) is the camera macOS picks first. Live reading (option B) stays a follow-up if the user wants it.
- **The camera sheet presented three levels deep** (Log > Add Food > Scan Barcode > camera) may not present or close correctly.
    - **Mitigation**: plan 20 found the nested Scan Label path worked. A macOS UI test takes a barcode photo from Add Food as well as from the Foods toolbar.
</details>

<details>
<summary>Implementation Risks</summary>

- **Existing Mac barcode UI tests use the old slot identifiers** (`barcode-choose-…`, `barcode-library-…`, `barcode-remove-…`).
    - **Mitigation**: move them to the `PhotoSlotSection` identifiers in the same change; iOS identifiers stay.
- **Overlap with #166** (removing the No Barcode button) in the same sheet's barcode step.
    - **Mitigation**: keep the toolbar as it is here. Whichever lands second rebases. See Notes.
- **No real camera on CI, the Mac VMs or the Linux VM**.
    - **Mitigation**: the stub camera covers the flow; the real path is listed as unverified in the PR and added to #136.
</details>

## Success Criteria

### Primary Success Criteria

1. On macOS, with a camera or in stub mode, the barcode step offers Take Photo…. A photo of a known barcode reaches the found step (or the user's own food) with that photo as the front, and a photo without one shows the not-found message.
2. On macOS, the barcode sheet's Front and Nutrition Panel slots offer Choose File…, Choose from Photos… and Take Photo…, then Replace and Remove, the same as Scan Label's.
3. With `-stub-label-scanner`, macOS UI tests (a) take the barcode photo with the stub camera, reach the found product, take the panel with the panel slot's Take Photo… and Check Label; (b) take an unknown barcode's front and panel with the slots' Take Photo… and Read Later; and (c) show the not-found state. The iOS barcode and scan tests pass unchanged.
4. `swift test` in `Packages/HealthCore` still passes, and CI passes.
5. Screenshots on macOS, in light and dark mode, of the barcode step with and without a camera, the not-found state, the found step with an empty and a filled panel slot, and the photos step with both slots filled, are in the PR description and meet the Demo Readiness checklist in `POST_EXECUTION.md`. Numbered step screenshots show the barcode → camera → found → panel flow.

## Self Validation

1. On Linux, run `swift test` in `Packages/HealthCore` and confirm exit code 0.
2. On the Mac VM (`scripts/mac-vm/run.sh`, `docs/mac-vm.md`), run the macOS `BarcodeTests` and `ScanFlowTests` before pushing.
3. Run `grep -n 'allowsMultipleSelection: true' HealthTracker/Scanning` and confirm no matches, and `grep -n 'PhotoSlotSection' HealthTracker/Scanning/BarcodeCaptureSheet.swift` and confirm it is used.
4. Push and confirm CI passes with `gh run watch`; inspect failures with `gh run view --log-failed`.
5. UI tests attach screenshots (XCUITest attachments, exported to CI's `ui-media` artifact) with realistic sample data (the bundled peanut butter barcode, the drawn sample photos): the states in Success Criteria 5, plus numbered steps for the flow, since XCTest records no video under `xcodebuild test`. Download them with `gh run download <run-id> -n ui-media`, look at each, and check it against Demo Readiness: VoiceOver labels name the barcode step or slot, no truncation, dark mode correct.
6. Embed the screenshots in the PR per POST_EXECUTION's "Pull Request UI Evidence", read the body back and confirm every attachment URL returns HTTP 200.
7. Add a comment to #136 listing the barcode checks for a real Mac: Take Photo… at the barcode step with the built-in camera, a USB webcam and a Continuity Camera iPhone, whether the barcode is read, and the panel photo's camera. List them as unverified in the PR.

## Documentation

Yes:

- **README.md**: in "Barcodes", the "On the Mac" paragraph adds Take Photo… (built-in, USB and Continuity Camera cameras, as in Mac cameras under Label scanning) for the barcode photo and the front and panel photos.
- **CLAUDE.md / AGENTS.md**: no change. No AGENTS.md exists.

## Resource Requirements

### Development Skills

SwiftUI on macOS (sheets, `PhotosPicker`, `fileImporter`), the existing `MacCamera` and `PhotoSlotSection`, Vision barcode reading through `BarcodeReader`, XCUITest on macOS.

### Technical Infrastructure

Xcode with the macOS 27 SDK (CI or the `utm-mac-1` VM), `xcodegen`. No new dependencies, entitlements or Info.plist keys. A real Mac with a camera and an iPhone for the user's manual check.

## Integration Strategy

The change is confined to the macOS side of `BarcodeCaptureSheet`, a stub-mode hook for the barcode photo, one string in `CameraUnavailableView`, the macOS UI tests and README. `MacCamera`, `PhotoSlotSection`, `BarcodeReader`, the barcode lookup, pending scans and iOS are unchanged.

## Notes

### Ordering With Other Plans

- **Lands after:** plan 20 (Mac photo import and cameras, archived) and plan 28 (build warnings CI gate, archived), both done. Plans 32 and 35 (barcodes, archived) built the sheet.
- **Lands before:** plan 24 (UI text review), recommended, so it reviews the new barcode-step and camera strings.
- **No required order (whichever lands second rebases):**
  - #166 (remove the No Barcode button): the same sheet's barcode-step toolbar. This plan doesn't change the toolbar.
  - plan 19 (recipe import, PR #144): reuses `MacCamera` and `PhotoSlotSection`; this plan changes only the shared denied string.
  - plan 23 (Add Food dialog, PR #147): changes `EntryForm`, which opens Scan Barcode. The entry point is unchanged here.
- Open PRs checked on 2026-12-05: none change `BarcodeCaptureSheet.swift`, `MacCamera.swift` or `PhotoSlotSection.swift`. PRs #156 and #143 touch `BarcodeTests.swift` and `ScanFlowTests.swift`, and several touch README; rebase before opening the PR.

### #166

#166 asks for the barcode step's No Barcode button to go, "disabled, like how the Scan Label button works". It is a separate bug fix with its own PR, kept out of scope here. If it lands first, this plan keeps whatever toolbar it leaves.

### Out of Scope

Live barcode reading from the Mac preview (option B, unless the user chooses it), any change to `MacCamera` itself, iOS, the barcode lookup, and #166.

### Change Log

- 2026-12-05: Created (st-create-plan) autonomously for #165.
- 2026-12-05: Refinement (st-refine-plan, autonomous clarification). Baseline review found: the slots' change was implied but not stated (now its own row and section); the multi-select file panel and unreadable-file handling were unspecified (resolved to match Scan Label); the stub reader finds no barcode, so CI couldn't reach the found step through the camera (stub hook added); the denied copy names only labels (generalised); the nested Add Food path wasn't tested (risk and UI test added); and real-camera checks had no home (a comment on #136). Live reading versus photo-then-read is left as the one Open row, with photo-then-read as the default.
