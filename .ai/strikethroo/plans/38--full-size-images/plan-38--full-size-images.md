---
id: 38
summary: "Open any stored food, recipe or scan photo at its full stored size in Quick Look, zoomable, on iOS and macOS"
created: 2026-12-05
---

# Plan: View Photos Full Size

## Original Work Order

From issue #164, "Make a way to see images full-size":

> I'm assuming the stored images are bigger than the thumbnails show. If so, we should be able to view the full image, at least at a size that details can be read.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| Are the stored images bigger than the thumbnails show? | Auto-resolved from the code: yes, every stored photo is larger than where it is drawn. See "What the app stores" under Background. A food's photo is a 512 px JPEG drawn at 40 pt. A pending scan's photos are 2048 px JPEGs drawn at 40 pt in the list and at most 320 pt wide while reviewing. |
| Which images does the viewer cover? | Assumption: every image the app keeps, at the size it keeps it. That is a food's or recipe's photo (`Food.thumbnailData`), a pending scan's front and panel photos (`PendingScan.frontPhotoData`, `panelPhotoData`), and the photos of a scan being reviewed (in memory, decoded at up to 4096 px by `ImageIO`). The capture slots before a scan runs (`PhotoSlotSection`, the iOS capture sheet) are left out: the user has just taken or chosen that photo. |
| Should food photos be stored larger, or should the nutrition panel be kept? | **Open — needs user.** Today a saved food keeps only the front, at 512 px (`LabelImage.thumbnailLongestSide`, JPEG quality 0.7). The panel is dropped when the scan is reviewed. Brand and product name are readable at 512 px, but small print is not. Options: **(A) Viewer only, storage unchanged (recommended).** No sync, backup or schema change. Saved foods show their 512 px front, and pending and in-review scans show 2048 px or more, which is enough for a panel's small print. **(B) Also store new food and recipe photos at 2048 px**, the size pending scans already use ("Large enough for the panel's small print, small enough to sync", `ScanPhotoData`). This is one constant in the same field, so there is no schema change. It applies only to photos saved afterwards, because the originals of existing photos are gone. Each photo has about 16 times the pixels, so it costs roughly that much more in iCloud and in backups, where photos are base64 (+33%) until plan 36 (#168) moves backups to a zip. **(C) B, plus keep the nutrition panel photo on the food.** This needs a new optional field, so it adds a new `VersionedSchema`, a migration stage, a backup field and `theBackupCoversEveryStoredProperty`, and it doubles the per-food cost of B. A is recommended because it answers the issue for every image the app keeps today, at no ongoing cost. B can follow as its own small change, ideally after plan 36. The cost of waiting is that photos saved in the meantime stay at 512 px. |
| What does the viewer look like? | Assumption: the system's Quick Look preview, through SwiftUI's `quickLookPreview(_:in:)` on both platforms. On iOS it is a full-screen preview with pinch and double-tap zoom. On macOS it is the Quick Look panel, which zooms with pinch, ⌘+ and ⌘−, and goes full screen. Quick Look is the platform's own image viewer, needs no new dependency, and is less code than a custom zoomable view. SwiftUI has no built-in zoomable image, and iOS would need a `UIScrollView` wrapper. Quick Look's own Share button stays: it only shares when the user taps it. |
| How does Quick Look get the image? | Assumption: the photo's JPEG bytes are written to a file in a single app-owned folder in the temporary directory. The folder is emptied before each preview and when the preview closes. The file is named after the food, for example "Cheerios.jpg", or "Front.jpg" and "Nutrition Panel.jpg" for a scan, because Quick Look shows the file name as its title. A scan photo under review is in memory only. It is encoded as a JPEG at its decoded size, quality 0.9, for the preview only, and is never stored. |
| Where does the user open it? | Assumption, kept minimal: (1) **Foods list**: a "Show Photo" context-menu item on a food or recipe that has a photo, and "Show Photos" on a pending scan that has photos (front and panel together, so Quick Look pages between them). (2) **Reviewing a scan**: tapping or clicking a photo in `ScanPhotosView` (New Food from a scan, Review…, Check Label) opens it, with the other photo of the scan alongside. (3) **On the Mac**, Space with one food or pending scan with a photo selected in Foods, as in Finder. Not covered: the Merge Foods sheet, the possible-duplicate rows, Log and the Add Food picker. They show small thumbnails only to tell foods apart (YAGNI). |
| Does the Mac get a menu command? (refinement) | Auto-resolved from CLAUDE.md ("every macOS feature gets menu-bar commands with keyboard shortcuts … and works with multiple windows"): **File > Quick Look Photo** (⌘Y, Finder's Quick Look shortcut, unused in the app). It acts on the focused window's Foods selection through a focused scene value, as Edit > Merge Foods… does (`MergeFoodsCommands`), and it is disabled when that selection has no photo. Space stays as the Finder-style shortcut in the list. |
| What if there is no photo, or it can't be opened? (refinement) | Assumption: the menu items are hidden when the selection has no photo. That includes a pending scan whose photos haven't synced yet (`PendingScan.hasPhotos` is false). A scan with only one photo says "Show Photo". If the image can't be decoded or written, an alert says "The photo couldn't be opened." with an OK button, and nothing else changes. |
| Does Edit Food show the food's photo? | Assumption: no. Edit Food doesn't show the stored photo today, and adding it to the form is outside the issue. The Foods list context menu reaches the photo. |
| Backwards compatibility? | Auto-resolved: under option A nothing stored changes. There is no schema, sync, backup or CSV change, and older app versions and backups are unaffected. Under B, older apps read the larger JPEG the same way. Under C, older backups restore with no panel photo. |
| Does this overlap other plans? | Auto-resolved, see Notes: plan 18 (PR #143) adds a recipe photo and shows it larger in the recipe editor. Plan 31 shows a food's photo in the Foods inspector. Plan 36 (#168) changes how backups store photos. Plan 24 reviews UI text. |

## Executive Summary

Every photo HealthTracker keeps is stored larger than it is shown. A food's or recipe's photo is a 512 px JPEG drawn as a 40 pt square in the Foods list. A pending label scan keeps 2048 px JPEGs of the front and nutrition panel, drawn at 40 pt in the list and at most 320 pt wide while reviewing. Nowhere can the user see a photo at the size it was stored, so the panel's small print can't be checked.

This plan adds one way to open any of those photos at full stored size in the system's Quick Look viewer, which zooms on iPhone, iPad and Mac. It is reached from the Foods list's context menu (on the Mac also File > Quick Look Photo, ⌘Y, and Space) and by tapping a photo while reviewing a scan. It reads the existing data and changes nothing that is stored.

Whether new food photos should also be stored larger, or the nutrition panel kept on the food, is left Open for the user. The plan recommends the viewer alone for now.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| A food's or recipe's 512 px photo is only ever drawn at 40 pt (decoded at 120 px). | "Show Photo" opens it at 512 px in Quick Look, zoomable. | Issue #164: see the stored image. |
| A pending scan's 2048 px photos are drawn at 40 pt in the list, and the user must start a review to see them larger. | "Show Photos" on the scan opens both in Quick Look. | Read the panel without starting a review. |
| While reviewing a scan, the photos are fitted to a 320 pt column (Mac) or the inspector (iOS), and can't be zoomed. | Tapping a photo opens it in Quick Look at its decoded size, zoomable. | Check small print against the form. |
| Storage: foods keep a 512 px front only, and the panel is dropped after review. | Unchanged, pending the Open question. | Size and sync cost are the user's call. |

### Background

What the app stores, at what size, and where it is shown (from `main`):

- **`Food.thumbnailData`** (`SchemaV9`, `@Attribute(.externalStorage)`, so a CloudKit asset when sync is on). It is made by `LabelImage.thumbnailJPEG` (longest side `thumbnailLongestSide` = 512 px, JPEG quality 0.7) from the scan's **front** photo only, when a scan is saved (`ScanReviewSheet`, `PendingDraftReview`) or a correction is applied (`CorrectionReview`). It is drawn by `FoodThumbnail` (40 × 40 pt, decoded at 120 px) in `FoodRow`, `MergeFoodsSheet` and `PossibleDuplicateSection`. Edit Food doesn't show it. In backups it is `thumbnail` (base64).
- **Recipe photos** (plan 18, draft PR #143) use the same field and size. The recipe editor shows them at most 512 × 240 pt.
- **`PendingScan.frontPhotoData` / `panelPhotoData`** (`SchemaV9`, external storage). They are made by `ScanPhotoData.jpeg` at 2048 px, quality 0.8. They are drawn at 40 pt in `PendingScanRow`, and during review in `ScanPhotosView` (fitted to 320 pt on the Mac, or the iOS inspector). They are deleted when the scan is reviewed or dismissed. In backups they are `frontPhoto` / `panelPhoto` (base64).
- **Scan photos being reviewed straight after capture** are in memory as `CGImage`s, decoded at up to 4096 px (`ImageImport.maxPixelSize`). They are shown in `ScanPhotosView` and dropped with the sheet, apart from the 512 px front thumbnail.
- **Recipe import photos** (plan 19, PR #144) are read and not kept.

## Architectural Approach

```mermaid
flowchart LR
    F["Food.thumbnailData<br/>512 px"] --> P
    S["PendingScan front / panel<br/>2048 px"] --> P
    R["Scan under review<br/>CGImage ≤ 4096 px"] -->|"JPEG 0.9,<br/>preview only"| P
    P["Photo preview helper<br/>writes temp JPEGs"] --> Q["quickLookPreview<br/>iOS: full screen, pinch zoom<br/>macOS: Quick Look panel"]
    M1["Foods context menu<br/>Show Photo / Show Photos"] --> P
    M2["Mac: File > Quick Look Photo ⌘Y<br/>or Space (one item selected)"] --> P
    M3["Tap a photo in<br/>ScanPhotosView"] --> P
```

### Photo Preview Helper

**Objective**: Turn whatever image is at hand into files Quick Look can open, with no stored change.

A small app-target helper takes a list of named images, each either JPEG `Data` (food and pending-scan photos, written as they are) or a `CGImage` (a scan under review, encoded once as JPEG at quality 0.9 at its decoded size). It writes them into one app-owned folder in the temporary directory, which it empties first, and returns the file URLs and the one to show first. A view modifier wraps `quickLookPreview(_:in:)`: it holds the URLs while the preview is shown and empties the folder when it closes. File names come from the food's name, made safe for a file name, or "Front" and "Nutrition Panel" for a scan. They are localized, because Quick Look shows them as the title. No HealthCore change: this is presentation only.

### Entry Points

**Objective**: Reach the photo from where the user already sees it.

- **Foods list context menu** (`FoodsView`'s `contextMenu(forSelectionType:)`): "Show Photo" for one selected food or recipe with `thumbnailData`, and "Show Photos" for one selected pending scan with photos (front first, then panel). The item is hidden when the selection has no photo, and disabled when several items are selected. On iOS this is the long-press menu, which VoiceOver also offers.
- **Mac menu and keys**: File > Quick Look Photo (⌘Y) for the focused window's selection, published as a focused scene value as Merge Foods… is. With exactly one food or pending scan with a photo selected in Foods, Space also opens the preview, and Space again (Quick Look's own behaviour) closes it. Space isn't bound in forms or text fields.
- **No photo or a failure**: the items are hidden without a photo (including a pending scan whose photos haven't synced yet), and a one-photo scan says "Show Photo". If decoding or writing fails, an alert says "The photo couldn't be opened." See Plan Clarifications.
- **`ScanPhotosView`**: each photo becomes a button with the accessibility label "Show the front photo" or "Show the nutrition panel photo". Activating it opens Quick Look on that photo, with the scan's other photo alongside. This covers New Food from a scan, Review… of a pending draft, and Check Label.
- If plan 18 has landed, tapping the recipe editor's photo opens it too. If plan 31 has landed, so does the Foods inspector's photo. Otherwise those plans add it (see Notes).

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **⌘Y or Space while a sheet is open**: the command must not preview the list's selection from behind a sheet.
    - **Mitigation**: publish the focused value only while no sheet is shown, as `FoodsView` already does for its Review command (`sheet == nil`).
- **Quick Look inside sheets**: `ScanPhotosView` sits in a sheet, and on the Mac in a column next to the form. Quick Look may not present from there, and the Space key may already be taken by a focused text field.
    - **Mitigation**: present from the sheet's root view. Bind Space only on the Foods list, not in forms. UI tests open the preview from both the list and a review sheet on each platform.
- **Temporary files left behind** if the app quits while a preview is open.
    - **Mitigation**: one fixed folder, emptied before every preview, so at most one preview's files ever remain.
- **Large in-memory photos**: encoding a 4096 px image for preview takes time on older devices.
    - **Mitigation**: encode off the main actor, and show the preview when the files are ready. Encoding happens only when the user asks.
</details>

<details>
<summary>Implementation Risks</summary>

- **UI tests and Quick Look**: on iOS the preview's content is drawn by a system service, and on macOS the Quick Look panel is its own window. Either may expose few accessibility elements to XCUITest.
    - **Mitigation**: assert that the preview opened (its navigation bar or panel window exists), and take full-screen screenshots with `XCUIScreen.main.screenshot()` so the image is visible in CI's `ui-media`.
- **Overlapping edits**: plans 18, 21 and 31 change `FoodsView.swift`, and plan 18 changes `MergeFoodsSheet` and adds a recipe photo section.
    - **Mitigation**: rebase on `main` before opening the PR. This plan only adds a context-menu item, a key handler and a button around `ScanPhotosView`'s images.
</details>

## Success Criteria

### Primary Success Criteria

1. On iPhone, iPad and Mac, "Show Photo" on a scanned food (and on a recipe with a photo, if plan 18 has landed) opens its stored photo in Quick Look, and it can be zoomed.
2. "Show Photos" on a pending scan opens its front and panel photos at their stored 2048 px. At full zoom, the sample panel's small print is legible in the screenshot.
3. Tapping a photo while reviewing a scan (New Food from a scan, Review…, Check Label) opens it in Quick Look.
4. On the Mac, File > Quick Look Photo (⌘Y) and Space open the preview for one selected food or scan with a photo in the focused window. The command is disabled otherwise.
5. Nothing stored changes: no schema, backup, sync or CSV change, and `swift test` and the HealthStore tests pass unchanged.
6. Screenshots of each entry point and the open preview, on iOS and macOS, are in the PR description and meet the Demo Readiness checklist in `POST_EXECUTION.md`.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm it passes.
2. Search for writes to `thumbnailData`, `frontPhotoData` and `panelPhotoData`, and confirm this change adds none.
3. Add UI tests on iOS and macOS, attaching screenshots (XCUITest attachments, exported to CI's `ui-media`), in light mode, using the existing sample data:
   - Save a food from the stub-camera scan flow (as `ScanFlowTests` does), open "Show Photo" from the Foods context menu, and capture the menu and the open preview.
   - Seed pending scans (the barcode UI-test seed in `UITestSeed+Barcodes`), open "Show Photos", and capture the panel photo zoomed in (pinch on iOS, ⌘+ on macOS).
   - Open a pending draft's review, tap the panel photo, and capture the preview over the form.
   - On macOS, select a food and choose File > Quick Look Photo, then press Space on another selection. Capture the menu and the Quick Look panel, and check that the command is disabled with no selection.
   - One dark-mode screenshot of the open preview on each platform (in the existing `testDarkModeScreenshots`), for Demo Readiness.
   - Number the screenshots of the scan → save → Show Photo → zoom flow, so they read as a sequence (XCTest can't screen-record under `xcodebuild test`, as earlier plans found). Make a video from them for the PR.
4. Push, and confirm CI's macOS, iPhone and iPad UI test jobs pass. Download `ui-media` (`gh run download <run-id> -n ui-media`) and look at every new screenshot. Check that the panel's text is readable when zoomed, the title shows the food's name, and VoiceOver labels exist on the photo buttons.
5. Add a `HealthTrackerTests` unit test of the helper: it writes the named files, empties the folder before the next preview and when the preview closes, and makes a food name safe as a file name (for example "Oats / bran"). It runs only in CI or on a Mac.
6. In the PR, list what only CI or a real Mac verified: pinch zoom on a device, the Quick Look panel's full-screen mode, and VoiceOver.

## Documentation

- README.md: one sentence in the Foods / label scanning section: "Show Photo" in a food's or scan's context menu (on the Mac, File > Quick Look Photo, ⌘Y, or Space) opens its photo in Quick Look, and tapping a photo while reviewing a scan does the same. No backup-format change (`docs/backup-format.md` is untouched under option A). No AGENTS.md exists, and CLAUDE.md needs no change.

## Resource Requirements

### Development Skills

SwiftUI `quickLookPreview` on iOS and macOS, context menus with `forSelectionType`, focused scene values for menu commands, key handling on macOS lists, ImageIO JPEG encoding, and XCUITest screenshots.

### Technical Infrastructure

Xcode with the iOS and macOS 27 SDKs (CI or the `utm-mac-1` VM), and `xcodegen`. No new dependencies: Quick Look is a system framework, reached through SwiftUI.

## Integration Strategy

App target only (`HealthTracker/Foods`, `HealthTracker/Scanning`, plus a small shared helper). It reads the existing photo data. Under option A, HealthStore, HealthCore, backups and sync are untouched. If the user picks B, `LabelImage.thumbnailLongestSide` (or the call sites' `longestSide`) changes, and the README and backup docs describe the larger photo. If the user picks C, the new field follows CLAUDE.md's schema and backup rules.

## Notes

### Ordering With Other Plans

- **Lands before:**
  - plan 24 (UI text review), user decision. Plan 24 reviews the text this plan adds ("Show Photo", "Show Photos", the button labels).
- **No required order (whichever lands second rebases):**
  - plan 18 (recipe photo and rating, PR #143): if it lands first, this plan makes the recipe editor's photo open Quick Look. If it lands second, plan 18 adds that, reusing this plan's helper. Recipe photos are already covered by "Show Photo" in Foods either way, because they use `thumbnailData`.
  - plan 21 / plan 31 (inspector, Foods inspector): if plan 31 lands first, this plan makes the inspector's photo open Quick Look. Otherwise plan 31 does.
  - plan 36 (backups as a zip, #168): independent under option A. If the user picks B or C, landing plan 36 first keeps backups from growing by base64's extra third.
- Not in scope: storing photos at a new size (pending the Open question), photos in Edit Food, Merge Foods or the possible-duplicate rows, editing or exporting photos beyond Quick Look's own Share button, and the watchOS app.

## Change Log

- 2026-12-05: Created from issue #164. Image sizes and display sites were established from the code on `main` and PR #143.
- 2026-12-05 (refinement): Added File > Quick Look Photo (⌘Y) per CLAUDE.md's menu-command rule, the no-photo, one-photo and failure states, a dark-mode screenshot, the helper's unit test, and the risk of previewing from behind a sheet. Scope otherwise unchanged. One Open question remains (photo storage size).
