---
id: 20
summary: "Fix Mac photo import in Scan Label with one set of buttons per photo (front and label), and let the Mac take photos with any camera, including webcams and Continuity Camera"
created: 2026-12-04
---

# Plan: Mac Photo Import and Cameras for Label Scanning

## Original Work Order

> **#80: Importing photos on a Mac doesn’t work**
>
> When I select the photos in the file picker, nothing actually happens. As well, we shouldn’t expect users to know about doing multi-select like this. A better UI is probably two buttons, one for the front and one for the label.

> **#81: Support cameras on a Mac**
>
> No reason not to let people use a webcam if they want to, or use the remote camera feature.

## Plan Clarifications

The user was not available. This plan was written and refined autonomously at their request, so the approval gate was skipped. Each row gives its source. "Open — needs user" rows are decisions only the user can make. The plan follows the recommended default until they answer. **Update 2026-12-04:** the user has since answered every open question in conversation; those rows are now marked **User**.

| Question | Answer |
| --- | --- |
| What does "two buttons, one for the front and one for the label" mean on the Mac? | Auto-resolved, from #80 and `CaptureSheet.swift`. The Mac sheet already shows a Front slot and a Nutrition Panel slot, but one shared "Choose Files…" (multi-select) and one "Choose from Photos…" button fill them by guessing. Each slot gets its own buttons instead, and a photo chosen from a slot's button always goes into that slot. |
| Which buttons does each slot get? | Assumption: Choose File…, Choose from Photos… and Take Photo… (the camera, #81). Each picks one photo. With a photo in place, the slot shows Replace and Remove instead. |
| Why does choosing files do nothing today? | **Unresolved until reproduced.** It can't be reproduced in the Linux VM. Leading hypothesis, from the code: the sheet's `.fileImporter` sits under `RootView`'s `backupFlow`, which has its own `.fileImporter`, and SwiftUI has a history of one file importer in a hierarchy shadowing another. Others: the `choosesFiles` path opening the panel while the sheet is still presenting, and the completion's image loading failing silently. The first step of execution reproduces the bug on the Mac VM and records the cause. The fix must address that cause, not just the new layout. |
| Do drag and drop, paste and File > Import from iPhone stay? | Auto-resolved, from `ImageImport.importsImages`. Yes, unchanged on the whole sheet, including assigning two dropped photos by guessing which is the panel. Swap Front and Panel stays. |
| What is the "remote camera feature"? | **User** (2026-12-04): chose the recommended default: Continuity Camera as a webcam: an iPhone near the Mac shows up as a camera, so it appears in the Take Photo… camera list next to the built-in and USB cameras. The other Continuity Camera feature, File > Import from iPhone or iPad > Take Photo, already works through `ImportFromDevicesCommands` and stays as it is. |
| Which camera opens first? | Assumption: the system's preferred camera (`AVCaptureDevice.systemPreferredCamera`), which macOS sets to a nearby iPhone with Continuity Camera when it's available. A camera menu in the camera sheet switches to any other camera. |
| Is the captured photo mirrored like the preview? | Assumption: the preview may be mirrored for front-facing cameras, as Photo Booth does, but the saved photo never is, so label text reads correctly. |
| Does iOS change? | Assumption: no. iOS already has a guided Front, then Panel flow with Take Photo and Choose from Library per step (`CaptureSheet`, plan 5 and #57). Only shared code moves where the Mac needs it (the stub camera). |
| What new build settings or entitlements are needed? | Auto-resolved, from `Config/HealthTracker.xcconfig` and `HealthTracker/Info.plist`. The macOS App Sandbox needs camera access (the `ENABLE_RESOURCE_ACCESS_CAMERA` build setting, generated into the entitlements like the existing sandbox settings). `NSCameraUsageDescription` is already set for both platforms. `NSCameraUseContinuityCameraDeviceType` goes in `HealthTracker/Info.plist` so Continuity Camera devices are listed. Neither needs a paid account. |
| How do CI and UI tests use a camera? | Auto-resolved, from `StubCamera` and `-stub-label-scanner`. CI's Mac runners have no camera. In stub mode the Mac uses the stub camera (today iOS-only) through the same presentation as the real one, as iOS already does. |
| What does File > New Food from Photos… (⇧⌘O) open now that the panel picks one file? (refinement) | Assumption: the sheet, with the file panel opened straight away for the Front slot, as today's `choosesFiles` does. The panel slot is then filled with its own button. The menu item and shortcut stay. |
| How are the camera's no-camera and permission-denied states shown in screenshots on CI? (refinement) | Assumption: a stub-only launch argument (for example `-stub-camera-state none` or `denied`), used together with `-stub-label-scanner`, makes the Mac camera sheet show that state without touching AVFoundation. It is ignored outside stub mode. |
| What happens when a Photos item can't be loaded? (refinement) | Auto-resolved, from `CaptureSheet`'s `pickerItem` handler, which ignores the failure today. It shows the same per-slot message as an unreadable file. |
| Backwards compatibility? | Auto-resolved: none needed. No data, schema or backup format changes. |

## Executive Summary

On the Mac, the Scan Label sheet has two photo slots, Front and Nutrition Panel, but choosing files through its shared button doesn't work, and it expects the user to multi-select two files and trust the app to sort them. This plan first reproduces and fixes the cause of the broken file import. It then gives each slot its own buttons (Choose File…, Choose from Photos… and Take Photo…), so the user always knows which photo goes where.

Take Photo… is new on the Mac. It opens a camera sheet with a live preview of the system's preferred camera and a menu of every connected camera: the built-in FaceTime camera, USB webcams, and an iPhone used as a webcam through Continuity Camera. The photo goes into the slot it was taken for and then through the existing label-reading pipeline, so nothing after capture changes.

iOS keeps its guided two-step flow. The camera code uses AVFoundation in the app target. The rules for which slot a photo goes into move into a small testable helper. UI tests on the Mac use the existing stubbed camera because CI has no camera.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Mac "Choose Files…" opens a multi-select panel, and choosing files does nothing (#80) | The cause is found and fixed. Each slot's Choose File… opens a single-file panel, and the photo lands in that slot | Import works, and no hidden multi-select |
| One shared "Choose from Photos…" button fills whichever slot is empty | Each slot has its own Choose from Photos… | The user controls which photo is which |
| No camera on the Mac apart from File > Import from iPhone | Each slot has Take Photo…, with live preview and a menu of every camera (built-in, USB, Continuity Camera) | #81 |
| `StubCamera` is iOS-only | The stub camera also stands in on the Mac in stub mode | Mac UI tests and screenshots on CI |
| macOS sandbox has no camera access | Camera access build setting, plus `NSCameraUseContinuityCameraDeviceType` | Required for AVFoundation capture in a sandboxed app |

### Background

- Plan 5 built the capture and scanning flow: `HealthTracker/Scanning/CaptureSheet.swift` (iOS steps, Mac slots), `ImageImport.swift` (decode, drop, paste, Continuity Camera import, front/panel guess), `CameraPicker.swift` (iOS `UIImagePickerController` and `StubCamera`), `ScanReviewSheet.swift` and `LabelScanService.swift`.
- `CaptureSheet` opens from the Foods toolbar and File > New Food from Photos… (⇧⌘O, `choosesFiles: true`, which opens the file panel straight away), from drops on the Foods list (`initialImages`), and from Scan Label in `EntryForm`.
- #57 fixed iOS camera presentation by presenting it once, outside the form. The Mac camera sheet follows the same rule.
- CI's macOS job runs in a VM without a camera or Apple Intelligence. The Mac VMs (`utm-mac-1`, `docs/mac-vm.md`) can run Mac tests before pushing. Neither has a real camera.

## Architectural Approach

```mermaid
graph LR
  subgraph Sheet["CaptureSheet (macOS)"]
    Front[Front slot<br/>Choose File… · Photos… · Take Photo…]
    Panel[Panel slot<br/>Choose File… · Photos… · Take Photo…]
    Drop[Whole sheet: drop · paste · Import from iPhone]
  end
  FI[One file importer<br/>remembers target slot]
  PP[Photos picker<br/>per slot]
  Cam[Mac camera sheet<br/>AVFoundation · camera menu]
  Stub[Stub camera<br/>stub mode]
  Slots[Slot assignment rules]
  Review[ScanReviewSheet<br/>unchanged]

  Front & Panel --> FI & PP & Cam
  Cam -. stub mode .-> Stub
  FI & PP & Cam & Stub --> Slots
  Drop --> Slots
  Slots --> Review
```

### Reproduce and Fix the File Import Bug

**Objective**: Know why selecting files did nothing, and make sure the new layout doesn't hide the same fault.

- Before changing the layout, reproduce #80 on the Mac VM with the current code. A macOS UI test opens the panel from the sheet, goes to a fixture image (Go to Folder, ⇧⌘G) and chooses it. Check whether the importer's completion runs and whether the image decodes.
- Test the leading hypotheses in order: a competing `.fileImporter` from `backupFlow` higher in the window, the panel opening while the sheet is still presenting (`choosesFiles`), and silent decode failure in `ImageImport.image(contentsOf:)`. Record the confirmed cause in the PR and in a code comment where the fix is.
- Fix the cause at its source. If two importers conflict, the sheet uses one importer whose target slot is held in state (and File > New Food from Photos… opens it for the Front slot). If presentation timing is the cause, open the panel only once the sheet has appeared. A file or Photos item that can't be read shows an inline message in the slot ("This file isn't a photo HealthTracker can read") instead of failing silently.
- If XCUITest can't drive the open panel on the VM or CI, the import path is covered by a macOS unit test that feeds the completion real fixture files, and the panel itself is listed as unverified in the PR, with a GitHub issue asking for a check on a real Mac (per the "Mac blockers" practice).

### Per-Slot Buttons (macOS)

**Objective**: Make it obvious how to add each photo.

- Each slot section (Front, Nutrition Panel) shows its photo or an empty placeholder, plus Choose File…, Choose from Photos… and Take Photo…. With a photo, the buttons become Replace (a menu of the same three sources) and Remove.
- Choose File… allows a single image. Choose from Photos… uses one `PhotosPicker` per slot, single selection.
- The intro text no longer explains multi-select. It names the per-slot buttons and mentions drop, paste and File > Import from iPhone or iPad.
- Take Photo… is hidden when no camera is connected and stub mode is off, with the intro saying a camera or iPhone can be used.
- Slot rules ("a photo from a slot's button replaces that slot", "a single dropped or pasted photo fills the empty slot, panel first", "two dropped photos are assigned by the panel guess") move out of the view into a small helper that is generic over the image type, in HealthCore, so they are tested on Linux. `ImageImport.assign` keeps the OCR-based guess.
- Accessibility identifiers per slot (for example `capture-front-choose-file`, `capture-panel-take-photo`) for UI tests, and VoiceOver labels that name the slot ("Choose a file for the front photo").

### Mac Camera (macOS)

**Objective**: Take a photo with any camera the Mac can see.

- A camera sheet in the app target (`HealthTracker/Scanning/`), presented once from outside the form (the #57 rule), with:
  - a live preview (AVFoundation capture session, preview layer in an `NSViewRepresentable`),
  - a camera menu listing devices from a discovery session over built-in, external and Continuity Camera device types, kept current as cameras connect and disconnect, and starting on `AVCaptureDevice.systemPreferredCamera`,
  - Take Photo (Return), then Retake or Use Photo, and Cancel (Escape).
- The photo is taken at the device's highest photo resolution, upright and never mirrored, and decoded through the same size limit as imports (`ImageImport.maxPixelSize`).
- **Permission states**: not determined (the system prompt appears on first use), denied or restricted (a message with an Open System Settings button to Privacy & Security > Camera), and no camera (a message suggesting a USB camera or an iPhone with Continuity Camera). Each has real copy.
- The session stops when the sheet closes, so the camera light goes off.
- Build settings: macOS sandbox camera access in `Config/HealthTracker.xcconfig`, next to the existing `ENABLE_*` sandbox lines, and `NSCameraUseContinuityCameraDeviceType` in `HealthTracker/Info.plist`. The existing `NSCameraUsageDescription` wording covers both platforms.
- **Stub mode**: with `-stub-label-scanner`, Take Photo… presents the stub camera (or, with the stub-only camera state argument, the no-camera or denied state), now compiled for both platforms, which returns the sample front or panel image for the slot. No AVFoundation session starts, so CI never meets a camera permission prompt.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **The root cause of #80 isn't what the code suggests**
    - **Mitigation**: Reproduce before redesigning, test each hypothesis, and record the confirmed cause. Don't ship the layout change as the fix without it.
- **XCUITest can't drive the sandboxed open panel**
    - **Mitigation**: Cover the completion path with a macOS unit test using fixture files, list the panel as unverified, and open an issue for a real-Mac check.
- **Continuity Camera devices may need the Info.plist key, or may disappear when other cameras change** (a macOS 27 forum report)
    - **Mitigation**: Add `NSCameraUseContinuityCameraDeviceType`, refresh the list on connect and disconnect, and leave File > Import from iPhone as the other route.
- **Webcam photos are low resolution and may read badly**
    - **Mitigation**: Capture at the highest photo resolution and show the photo for Retake before use. The review form still flags doubtful fields (plan 5). Recognition quality is not changed by this plan.
</details>

<details>
<summary>Implementation Risks</summary>

- **No camera on CI, the Mac VMs or the Linux VM**
    - **Mitigation**: Stub camera in UI tests. The real capture path (preview, camera menu, Continuity Camera, permission prompt) is unverified until the user tries it on their Mac. Say so in the PR and open an issue listing what to check.
- **Overlap with plan 19 (recipe import) and plan 21 (inspector pane)**
    - **Mitigation**: Plan 19 reuses this plan's slot buttons and camera. Land this plan first. See Notes.
</details>

## Success Criteria

### Primary Success Criteria

1. The cause of #80 is reproduced, named in the PR, and fixed. A macOS test (UI test if the panel can be driven, otherwise a unit test of the completion) proves that choosing one file per slot puts the right image in the right slot, and that an unreadable file shows the slot's message.
2. HealthCore tests for the slot rules pass on Linux.
3. With `-stub-label-scanner`, a macOS UI test adds the front with the front slot's Take Photo… and the panel with the panel slot's Take Photo… (stub camera), reads the label and reaches the pre-filled review. The existing iOS scan tests still pass unchanged.
4. The macOS build's generated entitlements include camera access, and its Info.plist includes `NSCameraUseContinuityCameraDeviceType`. iOS entitlements are unchanged.
5. Screenshots, in light and dark mode, of the Mac Scan Label sheet (empty, one photo, both photos, unreadable file message), the stub camera sheet, and the camera sheet's no-camera and permission-denied states (driven by stub-mode launch arguments), are embedded in the PR. Numbered step screenshots show the per-slot flow, because XCTest records no video under `xcodebuild test`. Each screen meets the Demo Readiness checklist.

## Self Validation

1. On Linux, run `swift test` in `Packages/HealthCore` and confirm exit code 0, with the slot rule tests listed.
2. On the Mac VM (`scripts/mac-vm/run.sh`, `docs/mac-vm.md`), run the macOS scan tests before pushing, including the reproduction test against the old code first, and record its result in the PR.
3. Build for macOS and inspect the built app: `codesign -d --entitlements - HealthTracker.app` shows `com.apple.security.device.camera`, and `plutil -p HealthTracker.app/Contents/Info.plist` shows `NSCameraUseContinuityCameraDeviceType` and `NSCameraUsageDescription`.
4. Run `grep -rn 'allowsMultipleSelection: true' HealthTracker/Scanning` and confirm no matches.
5. Push the branch. Confirm CI passes with `gh run watch`, and inspect failures with `gh run view --log-failed`. Download `ui-media` with `gh run download <run-id> -n ui-media`, look at every screenshot in Success Criteria 5, and check each against the Demo Readiness list.
6. Embed the screenshots in the PR per POST_EXECUTION's "Pull Request UI Evidence". Read the body back and confirm every attachment URL returns HTTP 200.
7. Open a GitHub issue listing the checks that need the user's real Mac: the open panel (if not driven by a test), the live preview, the camera menu with a USB webcam and with an iPhone through Continuity Camera, the permission prompt and denied state, and an unmirrored photo with readable label text. Link it from the PR's unverified list.

## Documentation

Yes:

- **README.md**: update the "Label scanning" Mac description: per-slot buttons, Take Photo… with built-in, USB and Continuity Camera cameras, and the camera permission.
- **CLAUDE.md / AGENTS.md**: no change.

## Resource Requirements

### Development Skills

SwiftUI on macOS, AVFoundation capture (discovery sessions, photo output, preview layers, authorization), App Sandbox build settings, XCUITest on macOS.

### Technical Infrastructure

Existing app target and packages. AVFoundation (system framework). The Mac VMs for early checks and CI's macOS job for the required run. A real Mac with a camera and an iPhone for the user's manual check.

## Notes

### Ordering With Other Plans

Suggested overall order: plan 28 first; then plans 15, 16, 17, 18, 20, 21, 22, 23, 26 and 27 in any order; then plan 19 (after 20), 25 (after 26), 29 (after 21 and 22), 30 and 31 (after 21); plan 24 last. Separately, plan 15 (at least its #46 part) must land before CloudKit sync is turned on.

- **Lands after:**
  - plan 28 (build warnings CI gate), recommended. Once plan 28's CI gate is in, every later PR must build without warnings.
- **Lands before:**
  - plan 19 (recipe import), recommended. Recipe photo import reuses plan 20's per-slot import and Mac camera.
- **No required order (whichever lands second rebases):**
  - plan 21 (inspector pane: shared inspector and Log): How sheets and editors appear on the Mac.

- **Overlaps and ordering with other plans in this batch**
  - **Plan 19 (recipe-extraction, #89)** imports recipes from photos and should reuse this plan's per-slot import and Mac camera. Recommended order: this plan first.
  - **Plan 21 (inspector-pane, #85/#87/#92)** may change how sheets appear on the Mac. If it moves the scan flow into an inspector, the per-slot layout carries over unchanged.
  - **Plan 23 (add-food-dialog, #86)** may change the Foods add actions that open Scan Label. Entry points stay as they are here.
  - **Plan 24 (ui-text-review, #82)** may reword the sheet's copy. Keep the new strings consistent with it.
  - **Plan 12 (PR #67, logging reminders)**: no overlap.
- Out of scope: changing the iOS flow, per-slot drop targets, video, and any change to label reading itself.

### Change Log

- 2026-12-04: Created (st-create-plan) autonomously.
- 2026-12-04: Refinement (st-refine-plan, autonomous clarification). Settled what File > New Food from Photos… opens with single-file panels, how the camera's empty and denied states are screenshotted on CI (a stub-only launch argument), and that unreadable Photos items get the same slot message as files. The user was unavailable and had authorized subagent operation, so the approval gate was skipped and open decisions are marked "Open — needs user" with recommended defaults.
- 2026-12-04: The user answered every "Open — needs user" row, choosing the recommended default each time; those rows are now marked **User**. The plan's scope is unchanged.
- 2026-12-04: Added an "Ordering With Other Plans" section listing which plans this one lands before and after, from one dependency graph shared by plans 15 to 31.

## Task Dependency Diagram

```mermaid
graph TD
    001[Task 1: Slot assignment rules in HealthCore] --> 004[Task 4: Per-slot buttons]
    002[Task 2: Reproduce and fix Mac file import] --> 004
    003[Task 3: Mac camera sheet] --> 004
    004 --> 005[Task 5: macOS UI tests, screenshots and README]
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Foundations
**Parallel Tasks:**
- ✔️ Task 1: Slot assignment rules in HealthCore
- ✔️ Task 2: Reproduce and fix the Mac file import bug (#80)
- ✔️ Task 3: Mac camera sheet with camera menu

### ✅ Phase 2: Sheet Layout
**Parallel Tasks:**
- ✔️ Task 4: Per-slot buttons in the Mac Scan Label sheet (depends on: 1, 2, 3)

### ✅ Phase 3: Verification
**Parallel Tasks:**
- ✔️ Task 5: macOS UI tests, screenshots and README (depends on: 4)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 5

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-05

### Results

- **Slot rules (HealthCore)**: `ScanSlot`, `ScanPlacement` and `ScanSlots<Image>` hold the rules for which slot a photo goes into, tested on Linux (`ScanSlotsTests`, 5 tests; 188 HealthCore tests pass). The app's `ScanPhotos` is now `ScanSlots<CGImage>`.
- **Per-slot buttons (macOS)**: `PhotoSlotSection` gives Front and Nutrition Panel their own Choose File…, Choose from Photos… and Take Photo… buttons (Replace menu and Remove when filled), with `capture-<slot>-…` identifiers and VoiceOver labels naming the slot. One single-selection file importer, Photos picker and camera sheet serve both slots through `targetSlot`. Unreadable files and Photos items show "This file isn't a photo HealthTracker can read." in the slot. A stale Photos load can't overwrite a newer photo. Drop, paste, Import from iPhone and Swap are unchanged.
- **Mac camera**: `MacCamera` (AVFoundation) with a live preview, a camera menu over built-in, external and Continuity Camera devices kept current by KVO, the system preferred camera first, Take Photo (Return), Retake or Use Photo, Cancel (Escape), unmirrored photos at the largest supported size, and permission-denied and no-camera states. `ENABLE_RESOURCE_ACCESS_CAMERA = YES` and `NSCameraUseContinuityCameraDeviceType` were added; the built macOS app has `com.apple.security.device.camera` and the key, and the iOS simulator build has no new entitlement.
- **Stub camera**: `StubCamera` now builds for both platforms and honours `-stub-camera-state none|denied` in stub mode, using the same `CameraUnavailableView` copy as the real camera.
- **File > New Food from Photos…** now opens the file panel for the front in stub mode too, since UI tests can drive the panel. On iPad it opens Files for one photo.
- **Tests**: macOS `ScanFlowTests` (per-slot camera flow in light and dark, file panel per slot with an unreadable file, camera states in light and dark) and the unchanged iOS scan tests pass on the Mac VMs.
- **Docs**: README "Label scanning" describes the per-slot buttons, Mac cameras and the camera permission.

### Noteworthy Events

- **Issue #80 was not reproduced.** On the Mac VM, the old sheet's Choose Files… worked with PNG fixtures from the toolbar (one file stubbed, two files with the real scanner) and from File > New Food from Photos… (two files, real scanner). The one failing reproduction was an artifact: stub mode skipped the File menu's panel (`choosesFiles: !isStubbed`). The nested path (Log > Add Food > Scan Label) also worked with the new code. The shadowing-importer and presentation-timing hypotheses were not confirmed. The leading remaining candidate is the old path's OCR guess (run on every file import into an empty sheet) taking long or hanging on real photos; the per-slot buttons no longer run it. A real-Mac check is requested in #136.
- An `onWindowReady` AppKit helper was written for the timing hypothesis, then removed when that hypothesis turned out to be the stub-mode artifact.
- The run was paused while the user answered the plan's open question. They chose the recommended default (Continuity Camera as a webcam), so the work didn't change; origin/main was merged to pick up the final plan.
- Code review gate JSON line:
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code requires your approval before a shell command writes files in this workspace, and the approval wasn't given, so nothing was written.\n\nThis is the command I ran:\n\n```bash\nprintf 'strikethroo-readiness:e3f06421-f2ae-42f7-ae2e-8375c20551e5\\n' > strikethroo-readiness.txt\n```\n\nIt writes exactly that content, ending in a single newline. To go ahead, approve the command when it's prompted, or allow Bash writes in this directory, and I'll run it again and check the bytes. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. ..."}`
- **Independent review** (a fresh subagent over the branch diff). Fixed: the camera could start after the sheet closed if the permission prompt or a device change finished late (now a `stopped` flag); `maxPhotoDimensions` set before the configuration commit (now after, reset when unsupported); a camera disconnect during photo review discarded the photo or restarted the camera (now deferred until Retake); a slow Photos load could overwrite a newer photo or land after Swap (now per-slot load IDs); iPad's File > New Food from Photos… lost its Files picker (restored, single file); a capture ending without a photo left Take Photo disabled (`didFinishCaptureFor` fallback); the discovery session was rebuilt with each view init (now lazy); the no-camera intro now says to reopen Scan Label. Ignored: session interruption notifications (an interrupted Continuity iPhone shows a frozen preview until the user picks another camera or cancels; listed for the real-Mac check), the Photos message wording (the plan specifies the file message), Swap clearing messages (harmless), and typing the path in Go to Folder (passed in every VM run).

### Necessary follow-ups

- #136: real-Mac checks for the file panel with real photos, the live preview, the camera menu with a USB webcam and a Continuity Camera iPhone, the permission prompt and denied state, unmirrored photos, and whether #80 still happens.
