---
id: 74
summary: "Make scanned and barcode data trustworthy before it becomes a food: show a barcode hit's nutrition and editable, re-cased name before Save, offer an existing food that matches, flag large Check Label differences, clear matching label checks by themselves, tidy the scan flow's words and photo steps, and fix the orange text that's hard to read"
created: 2026-12-16
---

# Plan: Trust in Scanned and Barcode Data

## Original Work Order

> Write Strikethroo plan 74, "Trust in scanned and barcode data", from findings B1, B7, B8, B9, B10, B13, B17, B20 (findings-B-foods.md) and D11, D16 (findings-D-crosscutting.md). Coordinator judgements in triage.md: show nutrition before saving a barcode hit (B1 first); re-case all-caps database names via a HealthCore rule (values untouched); Check Label all-or-nothing apply with threshold in HealthCore; auto-clear a matching label check; small photo-flow change first for B10; haptic on barcode found. Respect CLAUDE.md scanning rules (never auto-save AI output; BarcodeFoodStore; Food.replaceLabel; no network). Verify B13/B17 claims in BarcodeFoodStore and PendingScan code.

The findings (UX review of `origin/main` a40ac8c, 2026-12-16; read-only, nothing run on a device):

- **B1 (High)**: a barcode hit shows only name, brand, barcode and source; Save adds a food whose calories the user never saw, named in the database's capitals ("PEANUT BUTTER", 600 kcal per 100 g).
- **B7 (Medium)**: after a scan, a 30-row form with flags scattered through it, no count of what needs checking, and the photo behind an unlabelled icon that on iPhone covers the form.
- **B8 (Medium)**: Check Label has Close, Dismiss and Apply (Close and Dismiss sound alike; Dismiss deletes the scan); "600 kcal → 781 kcal" gives no hint that a 30 % jump is more likely a misread; the arrow row has no VoiceOver label.
- **B9 (Medium)**: the flow's words keep changing ("Scan Food", "Check the Label", "Scan Label"; Save or "Check Label"; two different Skips); with Apple Intelligence off, the photo step says the label "wasn't read" before any photo is taken.
- **B10 (Medium)**: two label photos take about eight taps.
- **B13 (Medium)**: a hand-entered food can never learn its barcode, and a barcode hit doesn't notice the user already has the product under their own name.
- **B17 (Low-Med)**: To Review keeps a "The label matches" row the user must open and dismiss; the correction row and its food share a name; nothing outside Foods says a scan is waiting.
- **B20 (Low)**: no feedback when a barcode is read; an existing food only gets highlighted.
- **D11 (Medium)**: orange status text is about 2.2:1 on white (To Review status, calorie goal warnings); unselected favourite stars are pale.
- **D16 (Low)**: "Tap Skip" in the scan sheet (rule 10 prefers "choose"); the Mac says "Click Skip".

## Plan Clarifications

The user delegated questions to the coordinator. **User** rows come from triage.md's "User decisions", **Coordinator** rows from its "Coordinator judgements"; **(Coordinator)** rows were decided while writing this plan, with the reasoning given.

| Question | Answer |
| --- | --- |
| What does a barcode hit show before Save? (B1) | **Coordinator**: its nutrition, before saving. B1 is done first. |
| Re-case all-caps database names? (B1) | **Coordinator**: yes, through a HealthCore rule used when the food is created. Nutrition values are untouched. |
| Per-value accept or reject in Check Label? (B8) | **Coordinator**: no. Apply stays all or nothing, with a clear warning on large differences. The threshold lives in HealthCore. |
| Clear a matching label check by itself? (B17) | **Coordinator**: yes. |
| How much of B10? | **Coordinator**: the small change first (move on to the panel photo by itself, open the camera straight away). The custom camera is not in this plan; judge it on a phone afterwards. |
| Feedback on a barcode read? (B20) | **Coordinator**: a success haptic. |
| How are names re-cased? | **(Coordinator)** Only a name (or brand) with no lower-case letters at all is changed, to title case word by word: "PEANUT BUTTER" → "Peanut Butter", "KRAFT" → "Kraft". Words containing a digit are lowered whole ("1.5KG" → "1.5kg", "2%" unchanged). Mixed-case text ("ONLY PEANUTS Kraft") is left alone, because it already carries someone's casing. Acronyms lose their capitals ("BBQ" → "Bbq"); that's accepted because the name is now editable on the found step. Title case rather than sentence case, because product names on packages and in My Foods are title-cased. |
| Where does re-casing apply? | **(Coordinator)** Wherever a bundled product's name is shown before or becomes a food: the found step's pre-filled Name and Brand, and `BarcodeFoodStore`'s new food. `BarcodeCatalogue.origin(of:named:)`, which finds the product a saved food came from by name, compares case-insensitively, so foods saved before and after this change still find their source. Foods already saved keep their names. |
| Can the user edit the name before Save? (B1) | **(Coordinator)** Yes, as the reviewer suggested: Name and Brand are text fields on the found step, pre-filled with the re-cased values. Save stays one tap. `BarcodeFoodStore` takes the edited name and brand, so creation stays in one place. |
| Which nutrition does the found step show? (B1) | **(Coordinator)** Energy, fat, carbohydrate and protein, plus the Serving and Package rows. Values are per serving when the product's serving has a weight or volume (scaled by HealthCore's `ServingScaler`, as everywhere else), else per 100 g or 100 ml; the section header says which. Read-only: correcting values is what the panel photo check is for. A missing value shows as a dash, never zero. |
| What does Use Existing on the found step do? (B13) | **(Coordinator)** When `Food.duplicateCandidates` matches the product (the user's own food is already ruled out by barcode), the found step shows them above Save with **Use Existing** only: no Update Existing, because overwriting a user's own values with volunteer-entered database values isn't what the user asked for. Use Existing gives that food the barcode through `BarcodeFoodStore.keep` (so the next scan finds it), queues the label check against it when a panel photo was added, creates no new food, and is one undoable edit. |
| Add a barcode to a hand-entered food? (B13) | **(Coordinator)** Yes, as the reviewer suggested: **Add Barcode…** in Edit Food when the food has none. It opens the barcode step of Scan Food on its own (live scanner and Choose Photo of Barcode on iOS; file, Photos and camera on the Mac). A barcode another food already has is refused with that food's name. The barcode is written on Save through `BarcodeFoodStore.keep`, inside Edit Food's existing edit, so it is undoable with the rest. No menu command: it's a row inside a sheet that already has one (Food > Edit Food). |
| Does auto-clearing mark the food as checked? (B17) | **(Coordinator)** No. A "checked" mark needs a new stored property, hence a new `VersionedSchema`, backup field and undo coverage, for a small cue. A matching check is deleted with its photos, and nothing about the food changes: that is exactly what "nothing would change" means. The photos aren't copied onto the food either, for the same reason. If the user wants the cue later, it's a separate plan. |
| When and where is a matching check cleared? | **(Coordinator)** By `PendingScanRunner`: right after a correction finishes reading, and on each run (launch, becoming active, new queue) for any ready correction on this store whose label now matches (the food may have been edited, or synced). The rule ("a correction clears by itself when `LabelCorrection.isEmpty`") is HealthCore's; HealthStore deletes it (`PendingScan.clearIfLabelMatches(in:)`). It isn't undoable, because the user did nothing; it's not AI output being saved either, because nothing is saved. |
| What does the large-difference flag say, and at what threshold? (B8) | **(Coordinator)** 20 % (`LabelCorrection` gains a `largeChangeThreshold` and a per-difference `isLargeChange`). A difference is large when both values are known and the scanned value differs from the saved one by more than 20 % of the larger of the two. Its row gets the orange triangle icon and "Check the photo" in secondary text. Values the food doesn't state aren't flagged. |
| What are Check Label's buttons? (B8) | **(Coordinator)** As the reviewer suggested: Close stays in the toolbar (closes, keeps the scan). The two outcomes move to full-width buttons at the bottom of the form: **Apply Scanned Label** (default action, still confirms) and **Keep Saved Values** (deletes the scan, undoable). The accessibility identifiers `correction-apply` and `correction-dismiss` stay. |
| Which words does the flow use? (B9, D16) | **(Coordinator)** Reviewer's list: found step title "Product Found"; the button is "Save", or "Save and Check Label" with a panel photo; the barcode step's Skip becomes "No Barcode"; the barcode footer becomes "Barcode won't scan? Choose No Barcode to take photos of the label instead." on iOS and "No barcode? Choose No Barcode to add photos of the label." in the Mac footers (D16: "choose" on both platforms). The photo step's Apple Intelligence notice says the photos will wait before anything is read: "Apple Intelligence is turned off, so labels can't be read now. The photos will wait in To Review." (one per reason). Correction rows are titled "Label check: Peanut Butter". The terms go in `docs/ui-text.md`'s glossary. Identifiers (`scan-skip`, `barcode-save`, `barcode-check-label`) never change. |
| What does B10's small change do exactly? | **(Coordinator)** On iOS, once the front photo arrives the sheet moves on to step 2 by itself. Step 2 shows the front photo as a small row with Retake, which goes back to step 1, so nothing is lost by moving on. When the front came from the camera, the camera opens again for the panel as soon as the first has closed; on first entering the photo step it opens straight away. Both only when camera access is already granted, never in stub mode, and not after a Photos pick (someone choosing from Photos wants Photos again). The Mac, which shows both slots at once, doesn't change. |
| What does the badge count? (B17) | **(Coordinator)** Scans that need the user: those whose To Review row is marked for attention (`PendingScanStatus.isAttention`), after auto-clearing. Shown on the Foods tab on iPhone and iPad and on the Foods sidebar row on the Mac. No badge at zero. |
| What happens when the barcode finds the user's own food? (B20) | **(Coordinator)** From Foods, it opens that food's read-only detail (plan 75's B5) on iPhone; on iPad and the Mac selecting it already shows it in the inspector. Until plan 75 lands, it keeps today's highlight. From Add Food, unchanged: it goes on to the amount. No manual "Enter Barcode…" (the reviewer recommended against it). |
| Which orange text changes? (D11) | **(Coordinator)** The two places with orange text: To Review status and `CalorieGoalWarningRow`. Each keeps an orange icon and draws its text in secondary (status) or primary (warning) colour, as `StaleIngredientsWarning` already does. Other orange uses in the app colour only icons (checked). The unselected favourite star (`FavoriteButton`) draws in `.secondary` at full opacity; the task finds why it renders pale blue (the borderless button's tint is the likely cause). |
| Refinement: what if the user clears the Name field on the found step? | **(Coordinator)** Save (and Save and Check Label) is disabled while the name is blank, as the food form's Save is (`FoodDraft.isValid`). A silent fallback to the database name would undo the user's edit. A blank brand saves no brand. |
| Refinement: does the found step behave differently from Add Food? | **auto-resolved** (`EntryForm` presents `ScanFoodSheet(reads: .now)`): the found step is shared. From Add Food, Save and Use Existing both hand the food to `onChoose`, which goes on to the amount form, as Save does today. |
| Refinement: how does "N values to check" count? (B7) | **(Coordinator)** One row per distinct flagged field (`LabelField`), in the form's order, so two flags on Energy are one row. The table-wide `.nutrients` flag is a row named "Nutrition" that scrolls to the Nutrition section. The grouping and order are a small HealthCore helper beside `LabelFlag`, tested on Linux; the view only draws it. |
| Refinement: which UI tests show the calorie goal warning? (D11) | **auto-resolved**: `WeightGoalTests.testEvidenceWeightGoalFloorWarning` already captures it; extend it rather than adding a test. |
| Is backwards compatibility needed? | **(Coordinator)** Nothing beyond the project's rules. No schema change, no backup change. Foods saved before this plan keep their capitals; only new ones are re-cased. |

## Executive Summary

A barcode hit today becomes a food without the user seeing a single nutrition value, and with the database's capitals for a name. That's the weakest point for trust in the food data, and this plan fixes it first: the found step ("Product Found") shows energy, fat, carbohydrate and protein per serving, the serving and package, and editable Name and Brand pre-filled through a new HealthCore re-casing rule. If the user already has the product under their own name, the step offers **Use Existing**, which gives that food the barcode instead of creating a second one. A success haptic marks the read. Edit Food gains **Add Barcode…**, so hand-entered foods can learn their barcode.

The panel check that follows becomes clearer and quieter. Check Label names its outcomes ("Apply Scanned Label", "Keep Saved Values") at the bottom of the form, flags any value that changed by more than 20 % (a HealthCore threshold) with "Check the photo", and reads each difference properly to VoiceOver. A check that finds nothing to change clears itself, so To Review only lists scans that need the user, and the Foods tab carries a badge with that count. Correction rows say "Label check: …" so they're not confused with the food.

The rest tidies the flow around it: one set of words (glossary entries in `docs/ui-text.md`), "No Barcode" in place of an ambiguous Skip, a photo-step notice that doesn't claim a read failed before any photo is taken, a photo step that moves on and reopens the camera by itself, a "values to check" summary at the top of the scan's review form with a photo thumbnail on iPhone, and readable status text instead of orange. Everything stays within the scanning rules: AI output still only pre-fills forms, foods are created only through `BarcodeFoodStore`, label changes only through `Food.replaceLabel`, and nothing goes to the network.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The found step shows name, brand, barcode and source; Save adds the food unseen | "Product Found" shows energy, fat, carbohydrate, protein (per serving when it has a weight, else per 100 g/ml), serving and package | B1: the user sees what they're adding |
| The food is named "PEANUT BUTTER" | Name and Brand are editable, pre-filled with all-caps text re-cased by HealthCore ("Peanut Butter") | B1: readable names, values untouched |
| A hit ignores the user's own food with another name | Use Existing lists name matches; choosing one gives it the barcode (and queues the check against it) | B13: no duplicate foods |
| A hand-entered food can never get a barcode | Edit Food has Add Barcode… when it has none | B13 |
| Nothing marks a read | Success haptic on iOS | B20 |
| An existing food found by barcode is only highlighted | Foods opens its detail on iPhone (after plan 75) | B20 |
| Check Label: Close, Dismiss, Apply in the toolbar; arrows with no label | Close in the toolbar; Apply Scanned Label and Keep Saved Values at the bottom; >20 % changes flagged; VoiceOver labels | B8 |
| "The label matches" rows wait in To Review | Matching checks clear by themselves | B17 |
| Correction rows share the food's name; nothing outside Foods shows a waiting scan | "Label check: Peanut Butter"; Foods tab/sidebar badge with the count | B17 |
| Skip, Save/Check Label, titles and notices use mixed words; "Tap Skip" | One glossary set: "No Barcode", "Product Found", "Save and Check Label", device-neutral footers, honest notice | B9, D16 |
| Eight taps for two label photos | The photo step moves on and reopens the camera by itself | B10 |
| The scan review form scatters flags, photo in an iPhone sheet over the form | A "values to check" section on top, each row scrolling to its field; on iPhone a photo thumbnail row in the form | B7 |
| Orange status and warning text (~2.2:1); pale unselected stars | Orange icons, secondary or primary text; stars in full-opacity secondary | D11 |

### Background

Verified against `origin/main` a40ac8c:

- **B13 is right.** `BarcodeFoodStore.food(for:region:in:)` returns the user's food only by barcode (`existingFood(for:in:)`), else creates one from the product; there is no name check. `ScanFoodSheet.found` does the same. `FoodDraft.barcode` is read-only in the form, and Edit Food's save (`FoodsView`, `.editFood`) never writes it. `BarcodeFoodStore.keep(_:on:in:)` already exists and refuses a barcode another food has.
- **B17 is right.** `PendingScan.finish(with:photoBarcode:)` stores any result; nothing in HealthStore, the runner or the app deletes a matching correction. `PendingScanStatus` shows "The label matches" for `correction.isEmpty`. `LabelCorrection.isEmpty` already ignores unread nutrients (applying keeps them), so it is the right "nothing would change" test.
- **B1, B8, B9, B10, B20, D11, D16** match the code (`ScanFoodSheet.foundStep`, `CorrectionReview`, `ScanFoodSheet.title`/toolbar/footers, `CameraPicker`'s `UIImagePickerController`, no `sensoryFeedback` anywhere, `PendingScanRow` line 52, `CalorieGoalWarningRow`). The capture-step notice reuses `ScanUnavailableReason.message` ("…so the label wasn't read…") from `Packages/LabelScanning`. **B7**'s iPhone inspector behaviour is from the API, not a device.
- **Re-casing touches tests and seeds.** `UITestSeed.seedPendingScansIfRequested` creates the seeded peanut butter through `BarcodeFoodStore.food`, and `BarcodeTests` and `ScanFlowTests` look for "PEANUT BUTTER". They change to "Peanut Butter". HealthStore's barcode tests may assert the product name too.
- **The seeded correction** (250 kcal per 32 g against 600 kcal per 100 g, so 781 vs 600) differs by about 23 % of the larger value: it shows the large-change flag in tests. The seed runs before `PendingScanRunner.start`, so a seeded matching correction is cleared by the runner's first pass, which a UI test can assert.
- **Other plans.** Plan 72 adds discard confirmation to the scan review and the iPhone Undo banner; plan 73 reworks `FoodForm` (labelled rows, flag messages naming their field, "More Nutrients" collapsed group); plan 75 adds the read-only food detail (B5) and changes the Foods toolbar. Implementation order puts 72 and 75 before this plan and 73 after it. Merge `main` before starting and follow whatever they changed: this plan's B7 summary must coexist with 73's collapsed group (73 must open the group when a flagged nutrient is in it; note it in 73's PR if 74 lands first), and B20's detail uses 75's presentation.

## Architectural Approach

```mermaid
flowchart TD
    subgraph HealthCore["HealthCore (Linux-tested rules)"]
        Casing["ProductNameCasing"]
        Origin["BarcodeCatalogue.origin: case-insensitive"]
        Large["LabelCorrection.isLargeChange (20 %)"]
        Clears["LabelCorrection clears by itself (isEmpty)"]
    end
    subgraph HealthStore
        BFS["BarcodeFoodStore.food(… name:brand:)"]
        Clear["PendingScan.clearIfLabelMatches"]
        Keep["BarcodeFoodStore.keep (existing)"]
    end
    subgraph App
        Found["Product Found step: nutrition, Name/Brand, Use Existing, haptic"]
        Steps["Barcode and photo steps: words, auto-advance, camera"]
        Check["Check Label review: buttons, flags, VoiceOver"]
        Review["To Review: auto-clear, row titles, badge, colours"]
        Form["Scan review form: values to check, iPhone thumbnail"]
        EditFood["Edit Food: Add Barcode…"]
    end
    Casing --> BFS --> Found
    Casing --> Found
    Large --> Check
    Clears --> Clear --> Review
    Keep --> Found
    Keep --> EditFood
```

No schema change, no backup change, no new dependency, no network call, no new menu command. Every new action is a button inside a sheet that already has a menu command (Scan Food ⇧⌘O, Food > Review Scan ⇧⌘R, Food > Edit Food), and every write goes through `ModelContext.edit(undoManager:_:)`, except the runner's automatic clearing, which isn't a user edit.

### HealthCore rules

**Objective**: the decisions this plan adds are Linux-tested, in the places CLAUDE.md names.

- `ProductNameCasing` (in `Barcodes/`): `display(_:)` returns the text re-cased as the clarification table says (only when it has letters and no lower-case letter; title case per word; words with a digit lowered), else unchanged. Unit tests cover all-caps names, mixed case, digits and units, accents ("CAFÉ" → "Café"), punctuation and hyphens ("WHOLE-WHEAT" → "Whole-Wheat"), and empty or whitespace text.
- `BarcodeCatalogue.origin(of:named:region:in:)` compares names case-insensitively (and against the re-cased name), so a re-cased or old all-caps food finds its product.
- `LabelCorrection`: `static let largeChangeThreshold = 0.2` and `NutrientDifference.isLargeChange` (both values known and `abs(scanned - current) > threshold × max(abs values)`). Tests with the seeded peanut butter numbers, small changes, zero and missing values.
- `LabelFlag` fields to check: a helper that turns a scan's flags into the distinct flagged fields in form order (name, brand, basis, serving weight, nutrients table, then nutrients in `Nutrient` order), for B7's summary. Tests with repeated and table-wide flags.
- The "clears by itself" rule: a computed property such as `LabelCorrection.clearsByItself` (true exactly when `isEmpty`), documented as the To Review rule, so the runner and any future caller share one definition.

### HealthStore

**Objective**: foods from bundled data and the clearing of checks stay in their single places.

- `BarcodeFoodStore.food(for:region:in:catalogues:)` gains optional `name` and `brand` parameters. A new food takes the given name (trimmed; the re-cased product name when nil or blank) and brand (trimmed, nil when blank; the re-cased product brand when nil). `makeFood(from:)` applies `ProductNameCasing` by default. Values, servings and barcode are as today. An existing food (`.existing`) is returned unchanged; its name is never touched.
- `PendingScan.clearIfLabelMatches(in:) -> Bool`: for a ready correction whose `correction?.clearsByItself == true`, deletes the scan (and so its photos) and returns true; otherwise does nothing. Doesn't save.
- Tests (macOS package job): name and brand overrides, default re-casing, existing food untouched; clearing a matching correction, keeping a differing, incomparable, unread or not-yet-ready one, and keeping a new food's draft.

### Product Found step (B1, B13, B20, B9)

**Objective**: the user sees what they're adding, under a readable name, and doesn't make a duplicate.

In `ScanFoodSheet`:

- Title "Product Found". Sections: Name and Brand text fields (pre-filled with `ProductNameCasing`), then Nutrition (header "Per Serving (2 tbsp, 32 g)"-style or "Per 100 g"/"Per 100 ml"; rows Energy in the user's energy unit, Fat, Carbohydrate, Protein, formatted as the food form formats them; Serving and Package rows when present), then Barcode and Source, then the footer and the panel photo as today. Scaling uses `ServingScaler`; no maths in the view beyond calling it.
- **Possible match**: when `Food.duplicateCandidates(for:)` (with the edited name and brand and the product's values) returns foods, a section above the product lists them (name, brand, energy, as `DuplicateRow` shows) with **Use Existing**. It re-runs as Name and Brand are edited (debounced, as `FoodForm` does). Use Existing, in one `edit(undoManager:)`: `BarcodeFoodStore.keep` on that food, and with a panel photo `PendingScan.queue(… food: thatFood …)`; then `onChoose(food)` and close. When `keep` returns false (another food has the barcode, a sync race), the food is still used and nothing else changes.
- **Save**: "Save", or "Save and Check Label" when a panel photo is added (identifiers unchanged), disabled while Name is blank. Passes the edited name and brand to `BarcodeFoodStore.food`. The step is shared with Add Food (`reads: .now`), where Save and Use Existing go on to the amount form through `onChoose`.
- **Haptic**: `.sensoryFeedback(.success, trigger:)` on the sheet, triggered when a barcode is read from the live scanner or a photo (whatever it then finds). iOS only in effect; no Mac change.
- **Existing food (B20)**: `ScanFoodSheet` reports "found the user's own food" separately from "saved or chose a food" (a second callback, defaulting to `onChoose`), so Foods can open the detail. Foods on iPhone presents plan 75's read-only detail for it; on regular width it selects it as today. Add Food passes nothing new.

### Barcode and photo steps (B9, D16, B10)

**Objective**: one set of words, an honest notice, fewer taps.

- Barcode step: the toolbar button reads "No Barcode" (`scan-skip` stays). Footers as in the clarification table, iOS and Mac.
- `ScanUnavailableReason` (LabelScanning) gains a second message for before reading, one per reason, such as "Apple Intelligence is turned off, so labels can't be read now. The photos will wait in To Review." The photo step's and found step's notice use it; the review after reading keeps `message`.
- B10 (iOS): after the front photo is set from the camera or Photos, `photoStep` becomes `.panel`. Step 2 shows a compact front-photo row with Retake (back to step 1). The camera opens on entering the photo step and again for the panel after a camera front photo, only when `AVCaptureDevice.authorizationStatus(for: .video) == .authorized`, the camera is available, and not stubbed. Reopening waits for the cover's `onDismiss` (the issue #56 rule: never change the form under a presentation). The stub camera path is unchanged, so UI tests still tap Take Photo; auto-advance is tested there.

### Check Label review (B8)

**Objective**: the two outcomes are clear, and a likely misread looks like one.

In `CorrectionReview`: toolbar keeps Close and Show Photos; Dismiss and Apply leave the toolbar. A last section holds two full-width buttons: **Apply Scanned Label** (`correction-apply`, default action, disabled when `canApply` is false, confirms as today) and **Keep Saved Values** (`correction-dismiss`, deletes the scan undoably). Difference rows gain an accessibility label, for example "Energy: saved 600, scanned 781 kilocalories" (built with the energy unit and nutrient formatters, whole sentences through `String(localized:)`), and, when `isLargeChange`, an orange triangle and "Check the photo" in secondary text under the values. The footer explains briefly that a large change is more often a misread. On the Mac the sheet's existing size still fits the buttons without scrolling for the seeded scan.

### To Review list (B17, D11)

**Objective**: To Review lists only what needs the user, and says so outside Foods.

- `PendingScanRunner`: after `live.finish(…)`, call `clearIfLabelMatches` and save. At the start of each `runWaitingScans` pass, sweep ready corrections in the store with `clearIfLabelMatches`, then save once. The scan's iOS notification isn't sent for a cleared check.
- `PendingScanStatus.title`: a correction's title is "Label check: \(food name)". Its accessibility identifier stays `pending-scan-<title>` (tests update to the new title).
- `PendingScanRow`: the attention status shows an orange triangle icon with the text in secondary colour (D11). Non-attention status unchanged.
- Badge: `RootView` queries pending scans and puts the attention count on the Foods tab (iOS `Tab(…).badge(_:)`) and the Foods sidebar row (Mac `.badge(_:)`), none at zero. Counting reuses `PendingScanStatus`.

### Scan review form (B7)

**Objective**: after a scan, the user knows how many values to check and can see the label beside them.

In `FoodForm`, when `flags` isn't empty: a first section "\(n) values to check" (1 handled singularly), one row per distinct flagged field from the HealthCore helper, naming the field ("Energy", "Serving Weight", "Brand"), each scrolling to its field (`ScrollViewReader` with ids on the flagged rows). On compact width (iPhone), the photos also show as a tappable thumbnail row at the top of the Nutrition section that opens Quick Look (the existing `photoPreview`); the inspector stays for regular width and the toolbar button keeps a title on iPhone so it isn't an unlabelled icon. New Food and Edit Food, which have no flags or photos, are unchanged.

### Edit Food: Add Barcode… (B13)

**Objective**: a hand-entered food can learn its barcode.

`FoodForm` shows an **Add Barcode…** row in Edit Food when the draft has no barcode (not in the scan review, which already has one or none by the scan, nor New Food). It presents a barcode-only sheet built from Scan Food's barcode step (extract the step into a view both use, so the live scanner, photo reading and Mac camera aren't duplicated). A read barcode another food has shows "\(other name) already has this barcode." and isn't kept; otherwise it fills the draft's Barcode row (with Remove until saved). Edit Food's save calls `BarcodeFoodStore.keep` inside its existing `edit(undoManager:)`, beside `RecipeStore.foodDidChange`.

### Calorie goal warning and favourite star (D11)

**Objective**: readable warnings and stars.

`CalorieGoalWarningRow`: orange triangle icon, text in primary colour. `FavoriteButton`: the unselected star renders in `.secondary` at full opacity (fix the tint that makes it pale blue; `.yellow` filled star unchanged). Check whatever plans 75 and 78 changed in these views first.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Re-casing mangles some names** ("BBQ", "McCAIN" is mixed so untouched, "PB&J"): **Mitigation**: only fully upper-case text changes, the name is editable on the found step, and the rule is a small HealthCore function with tests listing the accepted trade-offs.
- **`origin(named:)` stops finding the source of re-cased foods**: **Mitigation**: compare case-insensitively; a HealthCore test covers an all-caps product and a re-cased food name.
- **Auto-clear deletes a check another device is reviewing**: **Mitigation**: only a check whose label matches is cleared, so the review would have offered nothing; the review already handles a scan deleted underneath it (`PossibleDuplicateSection` pattern, `CorrectionReview`'s "can't be compared" branch). Test closing a review whose scan disappears.
- **Auto-opening the camera fights the presentation** (issue #56): **Mitigation**: reopen only from the cover's `onDismiss`, after the photo is added; never in stub mode.
- **Haptic, auto-camera and the iPhone thumbnail can't be seen in CI** (camera stubbed, no haptics in the Simulator): **Mitigation**: say so in the PR as unverified; ask for a device check.
</details>

<details>
<summary>Implementation Risks</summary>

- **Overlap with plans 72, 73 and 75** in `FoodForm`, the scan review and Foods: **Mitigation**: merge `main` first; B7's summary is separate from 73's field rows; B20 falls back to highlighting if 75 hasn't landed.
- **UI tests that match old strings** ("PEANUT BUTTER", "Check the Label", Skip, Dismiss, To Review row titles): **Mitigation**: identifiers never change; update the tests' visible-text lookups in the same task as the string change.
- **Build warnings fail CI**: **Mitigation**: run `scripts/mac-vm/run.sh build` before marking ready.
</details>

## Success Criteria

### Primary Success Criteria

1. Scanning a bundled barcode shows "Product Found" with energy, fat, carbohydrate and protein (per serving when it has a weight), serving and package, and Name and Brand fields pre-filled "Peanut Butter" / "ONLY PEANUTS Kraft" for the sample barcode; Save creates the food with the edited name and the product's values unchanged.
2. With a hand-entered "Peanut Butter" by Kraft in the store, the found step lists it with Use Existing; choosing it creates no food, gives it the barcode, and is undone by one Undo on the Mac.
3. Edit Food on a food without a barcode offers Add Barcode…; a new barcode is saved (undoable), and one another food has is refused with its name.
4. Check Label shows Close in the toolbar and Apply Scanned Label and Keep Saved Values at the bottom; the seeded energy row (600 → 781) shows "Check the photo"; its accessibility label reads as a sentence.
5. A correction whose label matches never appears in To Review (seeded matching scan cleared at launch); correction rows read "Label check: …"; the Foods tab (iOS) and sidebar row (Mac) show the attention count.
6. The flow's visible words match the new glossary entries in `docs/ui-text.md`: "No Barcode", "Product Found", "Save and Check Label", no "Tap"/"Click Skip", and the Apple Intelligence notice before reading doesn't say the label "wasn't read".
7. On iOS, taking the front photo moves the sheet to step 2 by itself, with the front photo shown and retakable.
8. The scan review form with flags opens on "N values to check"; choosing a row scrolls to the field; on iPhone a photo thumbnail row is in the form.
9. To Review status and calorie goal warnings draw text in secondary or primary colour with an orange icon; the unselected star is full-opacity secondary.
10. `swift test` passes in HealthCore; HealthStore tests, `build` (no warnings), and `ios --changed` / `macos --changed` pass on a Mac VM or in CI.
11. Screenshots of every changed screen (Product Found with and without a match, Check Label, To Review with badge, the review form's values-to-check section, Edit Food's Add Barcode row, the photo step's step 2) in light and dark on iPhone and Mac, plus a video of the iPhone barcode → Product Found → Save flow, are in the PR, and each screen meets the Demo Readiness checklist.

## Self Validation

1. Run `cd Packages/HealthCore && swift test` in the Linux VM; confirm the new `ProductNameCasing`, `origin`, `isLargeChange` and clearing tests run and pass.
2. Run `scripts/mac-vm/run.sh packages`, then `scripts/mac-vm/run.sh build`, then `scripts/mac-vm/run.sh ios --changed` and `scripts/mac-vm/run.sh macos --changed`. Exit 75 means no VM: push and rely on CI.
3. Extend the existing `BarcodeTests` and `ScanFlowTests` gate tests to assert criteria 1–8 with the stubbed scanner and seeds, adding seeds where needed (a hand-entered Kraft peanut butter for Use Existing; a matching correction in `-seed-pending-scans`). Extend the existing evidence tests (`testEvidenceScanFoodStepsDark`, `testEvidenceDarkAppearanceScreenshots`, and `WeightGoalTests.testEvidenceWeightGoalFloorWarning` for the calorie goal warning) to capture each changed screen, switching colour scheme with `setAppearance(_:in:)`, never relaunching for it. Record the iPhone barcode flow as a screen recording attachment.
4. Once the code is final, add the `ui-evidence` label, re-run CI, download `ui-media` with `gh run download <run-id> -n ui-media`, look at every screenshot against the Demo Readiness list (long names, larger text on iPhone, dark mode, VoiceOver labels), then remove the label.
5. Embed the screenshots and video in the PR as POST_EXECUTION.md describes and verify each attachment URL returns 200.
6. List as unverified in the PR: the haptic, the auto-opening camera, the live scanner, and the real iPhone inspector, which CI and the VMs can't exercise.

## Documentation

- `docs/ui-text.md` glossary: Scan Food, Product Found, No Barcode, Save and Check Label, Check Label (the review) and label check (the row, "Label check: …"), Apply Scanned Label, Keep Saved Values, To Review.
- README "Barcodes": the found step's nutrition and editable name, re-cased capitals, Use Existing, Add Barcode…, Apply Scanned Label and Keep Saved Values, large-change flags, matching checks clearing themselves, the badge; replace the Skip/Check Label/Dismiss wording. README "Label scanning": the values-to-check section and the photo step's auto-advance.
- CLAUDE.md, Barcodes bullet: add that bundled product names are re-cased only through HealthCore's `ProductNameCasing` (values untouched), and that a matching label check is cleared only through `PendingScan.clearIfLabelMatches` by the runner. No AGENTS.md exists.

## Resource Requirements

### Development Skills

SwiftUI on iOS and macOS (forms, sheets, `sensoryFeedback`, `ScrollViewReader`, tab and sidebar badges), SwiftData through the HealthStore helpers, Swift Testing, XCUITest with the stubbed scanner and seeds.

### Technical Infrastructure

The Linux VM for HealthCore; the Mac VMs (`scripts/mac-vm/run.sh`) and GitHub Actions for HealthStore, the app build and UI tests. No new dependency.

## Integration Strategy

Land after plans 72 and 75 per the implementation order (merge `main` first). If 75 hasn't merged, B20's detail falls back to highlighting and the PR says so. Plan 73 comes after this one; its PR should keep the values-to-check section and open "More Nutrients" when a flagged nutrient is inside it.

## Notes

- Not in this plan: a custom AVFoundation camera (B10's larger option), manual barcode entry (B20), per-value apply (B8), and a stored "checked" mark (B17). Each was weighed in the clarifications.
- No findings were dropped: B13 and B17 were checked against `BarcodeFoodStore` and `PendingScan` and are right.
- 2026-12-16 (refinement): Save disabled on a blank found-step name (no silent fallback); found step shared with Add Food made explicit; B7's count defined as distinct fields via a HealthCore helper; named the existing evidence test for the calorie goal warning.

## Execution Blueprint

### Dependency Diagram

```mermaid
graph TD
    001[Task 01: HealthCore rules] --> 002[Task 02: HealthStore barcode food and clearing]
    001 --> 006[Task 06: Check Label review]
    001 --> 008[Task 08: Scan review values to check]
    002 --> 003[Task 03: Product Found step]
    002 --> 007[Task 07: To Review clearing, titles, badge]
    003 --> 004[Task 04: Use Existing and existing food]
    003 --> 005[Task 05: Barcode and photo steps]
    005 --> 009[Task 09: Edit Food Add Barcode]
    003 --> 011[Task 11: Docs]
    004 --> 011
    005 --> 011
    006 --> 011
    007 --> 011
    008 --> 011
    009 --> 011
    010[Task 10: Readable warning and star]
```

No cycles.

**Validation Gates:**
- Reference: `.ai/strikethroo/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Rules and independent fixes
**Parallel Tasks:**
- ✔️ Task 01: HealthCore rules (casing, origin, large change, clearing, flagged fields)
- ✔️ Task 10: Readable calorie goal warning and favourite star

### ✅ Phase 2: Store and review screens
**Parallel Tasks:**
- ✔️ Task 02: HealthStore barcode food and clearing (depends on: 01)
- ✔️ Task 06: Check Label review (depends on: 01)
- ✔️ Task 08: Scan review form values to check (depends on: 01)

### ✅ Phase 3: Found step and To Review
**Parallel Tasks:**
- ✔️ Task 03: Product Found step (depends on: 02)
- ✔️ Task 07: To Review clearing, titles, badge (depends on: 02)

### ✅ Phase 4: Scan sheet follow-ons
**Parallel Tasks:**
- ✔️ Task 04: Use Existing and existing food detail (depends on: 03)
- ✔️ Task 05: Barcode and photo steps (depends on: 03)

### ✅ Phase 5: Edit Food
**Parallel Tasks:**
- ✔️ Task 09: Edit Food Add Barcode… (depends on: 05)

### ✅ Phase 6: Documentation
**Parallel Tasks:**
- ✔️ Task 11: Glossary, README and CLAUDE.md (depends on: 03, 04, 05, 06, 07, 08, 09)

### Post-phase Actions
After the last phase, run the Self Validation steps, add the `ui-evidence` label for iPad and changed-screen evidence (then remove it), and embed the screenshots and video in the PR per POST_EXECUTION.md. Tasks 04 and 05 both edit `ScanFoodSheet.swift`, and 06 and 07 both edit `PendingScansSection.swift`: run each pair one after the other on the plan's branch if conflicts appear.

### Execution Summary
- Total Phases: 6
- Total Tasks: 11

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-18

### Results

All 11 tasks in 6 phases are done, in PR #361.

- HealthCore: `ProductNameCasing`, case-insensitive `BarcodeCatalogue.origin`, `LabelCorrection.isLargeChange` (20 %) and `clearsByItself`, `flaggedFields`, `ProductNutritionPreview`.
- HealthStore: `BarcodeFoodStore.food(… name:brand:)` with default re-casing, `PendingScan.clearIfLabelMatches`.
- App: Product Found (nutrition, editable Name and Brand, Use Existing, haptic), "No Barcode" and the honest notice, the iOS photo step's auto-advance and camera, Check Label's bottom buttons and large-change flag, auto-cleared matching checks, "Label check: …" rows, the Foods badge, "N values to check" and the iPhone photo row, Add Barcode… in Edit Food, the readable warning row and star.
- Docs: glossary, README, CLAUDE.md.

Verified on the Mac VMs at the final code: package tests, `build` (no warnings, macOS and iPhone), `ios --changed` (37 tests, 3 quarantined skips) and `macos --changed` (47 tests). HealthCore `swift test` passes on Linux (518 tests).

### Noteworthy Events

- **Review gate** (JSON line, verbatim): `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code needs your approval before a shell command writes a file in this workspace, and that approval wasn't given. I haven't tried any other way to write it.\n\nThis is the command I ran:\n\n```bash\nprintf 'strikethroo-readiness:1187f64b-bb39-4ca2-ab70-e7bcf6ba4c8e\\n' > strikethroo-readiness.txt\n```\n\nTo go ahead, approve it when the prompt appears and I'll run it again, or allow shell writes in this workspace in your permission settings. Once it runs, I'll check the bytes to confirm it contains exactly that line, with one newline at the end. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code needs your approval before a shell command writes a file in this workspace, and that approval wasn't given. I haven't tried any other way to write it. This is the command I ran: ```bash printf 'strikethroo-readiness:1187f64b-bb39-4ca2-ab70-e7bcf6ba4c8e\\n' > strikethroo-readiness.txt ``` To go ahead, approve it when the prompt appears and I'll run it again, or allow shell writes in this workspace in your permission settings. Once it runs, I'll check the bytes to confirm it contains exactly that line, with one newline at the end. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}`
- **Independent review** (fresh general-purpose subagent, on `git diff origin/main...HEAD`), nine findings:
  - Fixed: (1) a check whose scan read nothing counted as matching and was cleared: `clearsByItself` now also needs the energy read and agreeing (`LabelCorrection.agreed`). (2) Use Existing listed foods that already have another barcode, which can't take this one: they're filtered out. (4) The camera reopened for the panel after retaking the front when a panel photo existed. (5) Casing lowered names like "OMEGA-3" and "A1": only words that start with a digit are lowered whole. (6) A Serving Weight row in "values to check" could scroll nowhere on a per-100 g label. (8) Two Mac assertions could pass vacuously: they now wait for the sheet to close.
  - Deferred: (3) hand-entered foods given a barcode are credited to the product data in Edit Food: issue #364 (needs a stored marker or new wording; a product decision).
  - Ignored: (7) `LocalizedStringKey(nutrient.name)` is how the form already localises nutrient names. (9) No test for Use Existing with a panel photo: the queue call is shared with Save, which is tested, and the stubbed read of that scan could match the seeded food and clear itself, so a UI assertion would race.
- Task 9 shares the barcode step through a barcode-only mode of `ScanFoodSheet` (`onBarcode`) instead of an extracted view, so the sheet keeps its one set of presenters (issue #56).
- On the Mac, a section that came or went above the focused Name field took the keyboard focus. Product Found's matches section therefore sits below Name and Brand. The food form may have the same problem with Possible Duplicate: issue #365.
- Plan 75 hadn't merged: a barcode that finds the user's own food from Foods still selects it. `ScanFoodSheet.onFindExisting` is the hook for 75's detail.
- Each task ran on the routed model (sonnet) as a subagent; the coordinator agent built and tested each phase on the Mac VMs and fixed what failed (lazy-row lookups on iPhone, the focus loss above).

### Necessary follow-ups

- #364: credit for bundled data on foods that were given a barcode later.
- #365: confirm and fix the Mac focus loss in the food form.
- Plan 75: open the food detail from `onFindExisting` on compact width.
- Plan 73: keep the "values to check" section, and open "More Nutrients" when a flagged nutrient is inside it.
- On a device: the success haptic, the camera opening by itself, the live scanner, and VoiceOver on Check Label.

