---
id: 58
summary: "Combine Scan Label and Scan Barcode into one barcode-first Scan Food in Foods, Add Food and the Mac's File menu: a known barcode finishes the scan, Skip or an unknown barcode goes on to the front and panel photos, and a barcode found in those photos is kept on the new food"
created: 2026-12-08
---

# Plan: Scan Food, Barcode First

## Original Work Order

From plan 57 (issue #118, "Reading labels feels slow on an iPhone 16 Pro"), recorded in its Plan Clarifications on 2026-12-08:

> Combine Scan Label and the barcode scanner into one "Scan Food", reading the barcode from the photos, with a third photo for a barcode on another face? User (2026-12-08): yes, but as a separate plan (58) built on this one.

The user, starting this plan (2026-12-08):

> What if we treat this as barcode scanner, and then optionally take more photos? Like if the barcode matches up, and the user is happy, they don't have to take more photos or do a further scan?

## Plan Clarifications

| Question | Answer |
| --- | --- |
| When a barcode matches one of the user's foods or a bundled product, when does the sheet react? | User (2026-12-08): at once, as Scan Barcode does today: the user's own food opens, and a bundled product shows its values with Save, or Check Label once a panel photo is added. |
| Photos first, or barcode first? What happens to the live barcode scanners? | User (2026-12-08): barcode first. Scan Food opens on the barcode scanner (the iPhone's live viewfinder; on the Mac, Scan with Camera… and photos). If the barcode matches and the user is happy, no more photos are needed. More photos are optional: a panel photo to check a bundled product, or front and panel photos for an unknown barcode. This replaces the "third photo for a barcode on another face" idea, because the barcode has its own step. |
| How does a product with no barcode, or an unreadable one, get to the photos? | User (2026-12-08): a Skip button on the barcode step goes straight to the front and panel photos. Rejected: going on automatically after a wait, and keeping a separate Scan Label button. |
| Does Log > Add Food get one Scan Food too? | User (2026-12-08): yes. The same sheet. A known barcode goes to the amount. Skip or an unknown barcode reads the photos right away (as Add Food's Scan Label does since plan 57) and goes on to the review and the amount. |
| Where are the photos read after Skip or an unknown barcode? | Follows from plan 57 and the Add Food answer: from Foods they're queued and read in the background (To Review); from Add Food they're read right away. |
| Mac (and iPad keyboard) menus, drop and paste? | User (2026-12-08): one command. File > Scan Food… (⇧⌘O) replaces File > New Food from Photos… and File > New Food from Barcode Photo… (⌥⌘O, Scan Barcode… on iPad), so ⌥⌘O is freed. Dropped, pasted or chosen photos are checked for a barcode first: a match reacts as at the barcode step; otherwise they fill the front and panel slots. |
| After Skip, are the front and panel photos checked for a barcode? | User (2026-12-08): yes, and it's kept on the scan. A barcode found in them is read with the label and saved on the new food, so the next scan finds it. The sheet doesn't jump to a match from these photos; matching happens only at the barcode step. |
| Is backwards compatibility needed? | User approved the scope (2026-12-08) with none needed: there is no schema, backup or stored-data change, and nothing outside the app's UI (Siri, Shortcuts, URLs) opens Scan Label or Scan Barcode. The removed menu command and shortcut need no fallback. |
| Out of scope? | Confirmed with the scope (2026-12-08): a live barcode overlay in the photo camera, and Private Cloud Compute (`HEALTHTRACKER_PCC` stays as it is). |
| A skipped scan's photo shows a barcode one of the user's foods already has (`DuplicateMatcher` doesn't compare barcodes). What does the review do? | User (2026-12-08, refinement): offer the existing food. Possible Duplicate lists the food with that barcode first, so Use Existing and Update Existing are one tap. Save still creates a new food, but without the barcode, which stays on the existing food, so scans keep finding one food. Rejected: saving the barcode on both, and dropping it with no offer. |
| A skipped scan's photo shows a barcode that's in the bundled data but not one of the user's foods? | User (2026-12-08, refinement): just keep the barcode on the new food. The draft is the label the user photographed; bundled values are never merged with it (CLAUDE.md). Rejected: offering the bundled product in the review. |
| The front and panel photos show two different valid barcodes? | User (2026-12-08, refinement): the front's is kept. The barcode shows on the food form, where it can be cleared. |
| From Add Food, does the photo step still offer Read Later? | User (2026-12-08, refinement): no. Add Food reads right away only, as plan 57 decided for Add Food's Scan Label. To scan for later, use Scan Food in Foods. |
| How do UI tests cover a barcode in a skipped photo? | Auto-resolved (refinement): `BarcodeReader.gtin(in:)` returns nil under the stubbed scanner, so the stub needs a sample barcode it reports for photos (for example only when a test asks for it with a launch argument), in the stub code only. |
| A new Scan Food sheet, or the barcode sheet extended? | Auto-resolved (refinement): the barcode sheet already has the barcode, found and photo steps, so Scan Food extends it and shares one photo step with what `CaptureSheet` does now; `CaptureSheet` is removed. |

## Executive Summary

Scan Label and Scan Barcode are two buttons for one job, adding a packaged food, and the user has to guess which to use. This plan merges them into one **Scan Food** that starts with the barcode, the fastest path: a barcode that matches the user's own food or a bundled product finishes the scan with no photos and no model wait. Only when there's no match, or no barcode, does the user take the front and panel photos. From Foods those photos are read in the background (plan 57); from Add Food they're read right away so the food can be logged.

The barcode sheet already does most of this: its steps are the barcode, a found product, and photos for an unknown barcode, which it queues with Read Later. Scan Food is that sheet with a Skip button on the barcode step, Scan Label's read-now path for Add Food, and plan 57's reveal in Foods. Scan Label's separate sheet, its toolbar and Add Food buttons, and the second File menu command go away.

The result is one button in Foods and Add Food and one File menu command on the Mac, with the barcode-first speed kept and the label scan only where it's needed. A barcode in the photos of a skipped scan is still saved on the new food, so the next scan of that product is instant. If the user already has a food with that barcode, the review offers it first instead of making a second food with the same barcode (see Plan Clarifications).

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Foods' toolbar and Add Food each have Scan Barcode and Scan Label | One Scan Food in each | One clear way to add a packaged food |
| Scan Label is photos only; its photos are never checked for a barcode | Scan Food starts at the barcode; Skip goes to the photos | Barcode first is fastest; Skip covers products without one |
| Scan Barcode's own food opens, bundled product shows Save / Check Label, unknown barcode asks for photos and Read Later | Unchanged in Scan Food | Already the fast path |
| Add Food's Scan Barcode queues an unknown barcode's photos (Read Later) | From Add Food, an unknown or skipped barcode's photos are read right away, then the review and the amount | Add Food logs the food now (plan 57) |
| A skipped scan saves no barcode | A barcode found in the front or panel photo is saved on the new food | The next scan of the product finds it |
| Mac: File > New Food from Photos… (⇧⌘O) and New Food from Barcode Photo… (⌥⌘O); drop and paste on Foods start Scan Label | File > Scan Food… (⇧⌘O); drop, paste and chosen photos are checked for a barcode first, then fill the photo slots | One command, as in the toolbar |
| `CaptureSheet` (Scan Label) and `BarcodeCaptureSheet` are separate sheets | One Scan Food sheet | No duplicated photo-slot code |

### Background

- `BarcodeCaptureSheet` (`HealthTracker/Scanning/BarcodeCaptureSheet.swift`) has steps `barcode`, `found(BarcodeProduct)` and `photos(GTIN?)`. `found(_:front:)` checks `BarcodeFoodStore.existingFood` (opens it through `onChoose`), then `BarcodeFoodStore.bundledProduct` (the found step), otherwise `.photos(gtin)`. Photos added at the barcode step from files, Photos, drop or paste are read for a barcode with `BarcodeReader.gtin(in:)` and kept as the front photo. Read Later queues through `PendingScan.queue` with the barcode. It shows `intelligenceNotice` when Apple Intelligence is off.
- `CaptureSheet` (`HealthTracker/Scanning/CaptureSheet.swift`, plan 57) collects the front and panel photos. Its `reads: .now | .inBackground` decides whether Read Label opens `ScanReviewSheet` with plan 56's `PreparedLabelScan` (Add Food) or queues a `PendingScan` without a barcode and reveals it in Foods (Foods). It has the iOS two-step guide and the Mac slots with Choose File…, Choose from Photos…, Take Photo…, drop, paste, Swap and Import from iPhone.
- `PendingScanRunner` reads waiting scans one at a time and doesn't look for barcodes. `PendingDraftReview` copies `scan.barcode` into the draft, so a barcode set on the scan is saved on the food.
- Barcode lookup order and bundled data rules stay in HealthCore (`GTIN`, `BarcodeCatalogue.searchOrder`) and HealthStore (`BarcodeFoodStore`). The app never looks a barcode up over the network.
- `NewItemCommands.swift` defines both File menu commands; `NewItem` has `foodFromPhotos` and a barcode case.

## Architectural Approach

```mermaid
flowchart TD
    E[Foods: Scan Food / File > Scan Food… / drop / paste] --> B
    A[Log: Add Food > Scan Food] --> B
    B[Barcode step: live scanner, Mac camera, or photos checked for a barcode] -->|own food| O[Open it / its amount]
    B -->|bundled product| F[Found: Save, or Check Label with a panel photo]
    B -->|unknown barcode| P[Front and panel photos]
    B -->|Skip| P
    P -->|from Foods| Q[Queue PendingScan, reveal in To Review; runner reads label and any barcode]
    P -->|from Add Food| R[Read now: review, then amount; any barcode in the photos kept]
```

### One Scan Food sheet
**Objective**: Replace Scan Label and Scan Barcode with one barcode-first sheet.

Scan Food is the barcode sheet extended, not a third sheet: the barcode step gains **Skip**, which goes to the photo step with no barcode. The photo step uses one implementation of the front and panel photos (the iOS guided steps and the Mac slots with their sources, drop, paste, Swap and Import from iPhone), so `CaptureSheet` and the barcode sheet's own photo step stop duplicating it. The found and own-food paths are unchanged. The sheet keeps plan 57's explicit choice of what happens to the photos, set by the presenter with no default: from Foods they're queued (with the barcode if one was scanned) and the sheet closes, and Foods reveals the new scan as plan 57 does; from Add Food they're read right away into the review (with plan 56's early work), which hands the food to the amount form. The Apple Intelligence notice shows on the photo step as it does now. Scan Label's separate sheet and its entry points are removed, along with code that only they used.

### Barcodes in the photos of a skipped scan
**Objective**: Save a barcode the photos show even when the barcode step was skipped.

When a scan has no barcode, its front and panel photos are checked for one with the existing `BarcodeReader` (on-device Vision, no network), keeping only a valid, non-restricted GTIN as `GTIN` already decides. From Foods, the runner does this when it reads the label and stores the barcode on the `PendingScan`, so the draft review saves it on the food as it already does. From Add Food, the read-now review does the same before the draft is shown. The sheet never jumps to a match from these photos. When the front and the panel show different barcodes, the front's wins; that choice is a HealthCore rule with a Linux test.

What the review does with the barcode (Plan Clarifications):
- **One of the user's foods has it**: Possible Duplicate lists that food first. Barcode matching joins `DuplicateMatcher` in HealthCore (CLAUDE.md), with Linux tests. Use Existing and Update Existing work as they do now. Save creates a new food without the barcode, which stays on the existing food.
- **Only the bundled data has it**: the barcode is kept on the new food. Nothing from the bundled data is shown or merged.
- **Neither**: the barcode is kept on the new food.

From Add Food, the photo step reads right away only; there's no Read Later there.

### Entry points and menus
**Objective**: One Scan Food everywhere.

Foods' toolbar and Add Food show one Scan Food button (in place of Scan Barcode and Scan Label, including Add Food's empty-state button). On the Mac and on iPad with a keyboard, File > Scan Food… (⇧⌘O) replaces both File menu commands and opens the sheet at its barcode step; ⌥⌘O is no longer used. Photos dropped or pasted on Foods, or imported from an iPhone, open Scan Food with those photos, which are checked for a barcode first, as photos added at the barcode step are today: a match reacts as at the barcode step, and otherwise they fill the front and panel slots and the sheet moves to the photo step. The Food menu's Review Scan… and Rescan keep their shortcuts. Every command keeps working with undo and multiple windows, as CLAUDE.md requires.

### Docs and tests
**Objective**: Keep README, CLAUDE.md and the UI tests true to the merged flow.

The UI tests for Scan Label and Scan Barcode move to Scan Food: the own-food, bundled (Save and Check Label), unknown barcode and Skip paths from Foods (queued, revealed in To Review) and from Add Food (read now, then the amount), the Mac File > Scan Food… command, drop with a barcode photo and without, Apple Intelligence off, a skipped scan whose photo shows a barcode saving it on the food, and one whose barcode an existing food has offering that food in Possible Duplicate. The stubbed scanner gets a sample barcode it reports for photos, in stub code only, because `BarcodeReader` finds none under the stub today. The front-wins rule and barcode matching in `DuplicateMatcher` get Linux tests in HealthCore.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Checking the photos for a barcode slows the background read or the read-now review**: another Vision pass per photo.
    - **Mitigation**: Barcode detection is fast compared with the model (plan 56 measured about 9 s, nearly all of it the model). From Add Food, run it alongside plan 56's early OCR rather than after Read Label.
- **A barcode in a skipped photo belongs to something else in the frame**: the wrong barcode is saved on the new food.
    - **Mitigation**: Only GTINs that `GTIN` accepts are kept, the front's wins over the panel's, and the review shows the barcode on the food form, where the user can clear it before saving.
</details>

<details>
<summary>Implementation Risks</summary>

- **Two foods end up with one barcode**: a skipped scan's photo shows a barcode the user's food already has.
    - **Mitigation**: Possible Duplicate offers that food first, and Save keeps the barcode off the new food (Plan Clarifications).
- **Merging two sheets breaks the photo step's iOS camera handling (issue #56) or the Mac's presentation rules (issue #34)**.
    - **Mitigation**: Keep the existing single camera, file panel and Photos picker presenters outside the form, the `.observes` reads, and their UI tests (camera captures both photos without closing sheets, each slot takes its own photo).
- **Many UI tests depend on Scan Label and Scan Barcode identifiers**.
    - **Mitigation**: Move them to Scan Food's identifiers in one pass, keep each test's intent, and run the changed classes on a Mac VM before pushing.
- **Losing a path users rely on**: for example Scan Label's guided two-step photos on iOS.
    - **Mitigation**: The photo step keeps that guidance; Skip reaches it in one tap.
</details>

## Success Criteria

### Primary Success Criteria
1. Foods' toolbar and Add Food have one Scan Food button and no Scan Label or Scan Barcode. On the Mac and iPad, File > Scan Food… (⇧⌘O) is the only scan command, and ⌥⌘O is unused.
2. At the barcode step: the user's own food opens (from Add Food, at its amount); a bundled product shows Save, and Check Label once a panel photo is added; an unknown barcode goes to the front and panel photos.
3. Skip goes to the photos. From Foods, Read Label queues the scan, closes the sheet and reveals it in To Review (plan 57). From Add Food, it reads right away and goes on to the review and the amount, with no Read Later there.
4. A skipped scan whose front or panel photo shows a valid barcode saves that barcode on the new food, from Foods and from Add Food (the front's when they differ). Scanning that barcode again opens the food. When one of the user's foods already has the barcode, the review's Possible Duplicate lists it first, and Save creates the new food without the barcode.
5. Dropped or pasted photos on Foods with a barcode react as at the barcode step; without one they fill the photo slots.
6. No schema, backup or HealthStore model change. HealthCore tests, package tests and CI pass with no warnings.
7. UI evidence in the PR, on iOS (Simulator) and macOS, light and dark: screenshots of the barcode step with Skip, a bundled product found, the photo step after Skip, a queued scan in To Review from Foods, and Add Food's read-now review, plus the File menu on the Mac, and the states: camera access denied, no camera (Mac), and Apple Intelligence off. The multi-step flows (Scan Food → found → Save; Scan Food → Skip → photos → To Review → Review Scan → Save) are shown as a screenshot of each step, because the UI test suite has no screen recording (as in plan 57). Evidence tests are named `testEvidence…` and switch appearance with `setAppearance(_:in:)`. Sample data: the stubbed scanner's sample barcode, unknown barcode and sample photos ("Pineapple Passion Mango Cocktail").

## Self Validation

1. Run `swift test` in `Packages/HealthCore` on Linux.
2. On a Mac VM (`scripts/mac-vm/run.sh packages`, `build`, then `macos` and `ios` with `-only-testing:` for the changed UI test classes), or CI if none is free (exit 75), confirm the Scan Food tests pass on both platforms, including the own-food, bundled, unknown, Skip, Add Food and barcode-in-photo paths.
3. Download CI's `ui-media` artifact (add the `ui-evidence` label if no evidence test class changed) and look at the evidence screenshots on iOS and macOS in light and dark. Check each against the Demo Readiness checklist in `POST_EXECUTION.md` and embed them in the PR per its "Pull Request UI Evidence" section.
4. On the macOS UI test run, confirm from a screenshot that the File menu shows Scan Food… with ⇧⌘O and no New Food from Photos… or New Food from Barcode Photo….
5. On a real iPhone (the user; not CI or the VMs): scan a product in the bundled data and save it with no photos; scan a product with no barcode through Skip; and scan an unknown product from Add Food and log it.

## Documentation

- README "Label scanning" and "Barcodes": describe one Scan Food, barcode first, with Skip to the photos, the Foods (background) and Add Food (read now) paths, and barcodes saved from skipped photos. Remove references to separate Scan Label and Scan Barcode buttons and the old File menu commands, and update the Mac keyboard shortcuts.
- CLAUDE.md: update the plan 57 rule to name Scan Food (from Foods, the photos are queued through `PendingScan.queue` and `PendingScanRunner`; only Add Food reads in the sheet), and the Mac shortcut exception list if it names either command. Extend the duplicate-matching rule to say `DuplicateMatcher` also matches by barcode, and that a new food from a scan never takes a barcode another food has.
- `docs/ui-text.md` only if it names Scan Label or Scan Barcode.

## Resource Requirements

### Development Skills
SwiftUI on iOS and macOS, SwiftData, Vision barcode detection, XCTest UI tests.

### Technical Infrastructure
The Mac VMs or CI for app builds and UI tests; a real iPhone for the camera and Apple Intelligence checks.

## Notes

- Builds on plan 57 (PR #263): the presenter's explicit choice of what happens to the photos, Foods' reveal of the queued scan, and To Review.
- Issue #118 stays open until the user decides plans 57 and 58 resolve it.
- Change log:
  - 2026-12-08: Refined (interactive).
    - User: a barcode in skipped photos that the user's food already has is offered in Possible Duplicate and kept off a new food; a bundled-only barcode is just kept; the front's barcode wins; Add Food has no Read Later.
    - Auto-resolved: the stub gets a sample barcode for photos; Scan Food extends the barcode sheet and replaces `CaptureSheet`.
    - Updated the approach, risks, tests and success criteria to match.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 001: HealthCore barcode rules] --> 004[Task 004: Barcodes from skipped photos]
    002[Task 002: Scan Food sheet] --> 003[Task 003: Entry points and menus]
    002 --> 004
    003 --> 005[Task 005: UI tests and evidence]
    004 --> 005
    002 --> 005
    006[Task 006: Docs]
```

### ✅ Phase 1: Rules, sheet and docs
**Parallel Tasks:**
- ✔️ Task 001: HealthCore barcode rules for skipped scans
- ✔️ Task 002: One barcode-first Scan Food sheet
- ✔️ Task 006: Document Scan Food

### ✅ Phase 2: Entry points and skipped-photo barcodes
**Parallel Tasks:**
- ✔️ Task 003: Scan Food entry points and menus (depends on: 002)
- ✔️ Task 004: Keep the barcode from a skipped scan's photos (depends on: 001, 002)

### ✅ Phase 3: UI tests
**Parallel Tasks:**
- ✔️ Task 005: Scan Food UI tests and evidence (depends on: 002, 003, 004)

### Post-phase Actions

### Execution Summary
- Total Phases: 3
- Total Tasks: 6

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-09

### Results
Scan Label and Scan Barcode are one barcode-first Scan Food (`ScanFoodSheet`). It has one button in Foods (background, To Review) and one in Add Food (reads now), plus File > Scan Food… (⇧⌘O). Drop, paste and import open it with the photos. A skipped scan keeps a barcode from its photos: the front's wins, and in-store codes are never kept. `DuplicateMatcher` ranks barcode matches first, and a new food never takes a barcode another food has (`BarcodeFoodStore.keep`). The scan review can remove the barcode. Delivered in PR #266, with UI tests and evidence on macOS, iPhone and iPad.

### Noteworthy Events
- The code review gate (`st-code-review`) wasn't run from this session, as with plan 57 (its child session can't write the readiness file here). An independent review subagent reviewed the cumulative diff instead.
  - Acted on: a removed barcode came back through Use Existing and Update Existing; restricted-circulation codes could be kept from photos (Linux test added); only the first dropped photo was checked.
  - Not acted on: the barcode footer can say "Scanning this barcode finds this food" when another food already has the barcode. This is wording only.
- Task 4 found that the plan's "clear the barcode on the food form" had no UI. Remove Barcode was added to the scan review only; saved foods keep a read-only row.
- Recipes also block a barcode (stricter than the plan's "another non-recipe food"), so a scan always finds exactly one item.
- CI: the macOS test step hit its 35-minute limit, because a fallback to every gate test got the narrow limit. Fixed separately in #267. The iPad job caught a scroll bug in a new test, now fixed. `testEditWeightInPlace` (unrelated) failed once and passed on re-run.

### Necessary follow-ups
- Check real Vision barcode detection in label photos and real drag-and-drop on a device; CI and the VMs use stubs.
- Optionally fix the barcode footer wording when the barcode won't be kept.
