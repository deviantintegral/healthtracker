---
id: 5
summary: "On-device AI nutrition label scanning (Vision OCR + Foundation Models) that drafts Foods from photos, no barcodes, PCC-ready"
created: 2026-12-03
---

# Plan: AI Nutrition Label Scanning

## Original Work Order

> The third plan will set up scanning of food labels to populate a database. It notably will not use barcodes or UPCs - those databases vary in different regions, and are often confusing. Instead, it will take a picture of a product and nutrition label and use AI to parse the information. Ideally, this is all done using on-device models. I have an iPhone 16, so if that can handle this that's what we want. Otherwise, we will need to go off-device, in which case we need to research what Apple offers, or add support to call a system like OpenRouter.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| Which AI tiers? | On-device first: Vision OCR plus the on-device Foundation Models model with an image prompt. The model is used through Apple's `LanguageModel` protocol so Private Cloud Compute (PCC) can be turned on with a build flag after Apple Developer Program enrolment. No third-party AI and no OpenRouter. |
| What is captured? | A guided two-shot flow: the product front (name, brand, size) then the nutrition panel. Each shot can be retaken or skipped, and photos can come from the library. |
| Are photos kept? | The product-front photo is downscaled and stored on the Food as a thumbnail, synced as a CloudKit asset. The nutrition-panel photo is discarded after parsing. |
| Mac support? | Full support: File > New Food from Photos… (open panel), drag and drop onto the Foods window, paste (⌘V) and Continuity Camera import from iPhone, all using the same pipeline. |
| How is accuracy checked? | The user supplies about 10–20 real label photo pairs with hand-entered expected values. A device-run evaluation reports per-field accuracy. CI covers only the deterministic parts. |
| Backwards compatibility? | None required. The schema change (thumbnail) is additive. |
| The repo is public. Where do evaluation fixtures live? | User (refinement, 2026-12-03): committed to the repo, cropped to the product and label, with documented cropping guidance. |
| Phone photos carry EXIF location data. How is that kept out of the public repo? | Auto-resolved, following from the answer above: fixtures must have metadata stripped (re-export, or `exiftool -all=`). A LabelScanning unit test reads every fixture with ImageIO and fails if any has a GPS dictionary, so CI blocks a leak. ImageIO is an Apple framework, so no new dependency. |
| How is UI work shown in review? | User request (refinement): the plan's PR embeds screenshots of the scan entry points and the pre-filled form with a flagged field, and a video of the stubbed scan flow, per the Strikethroo POST_EXECUTION hook. |

## Research Findings (2026-12-03)

These findings decide whether the iPhone 16 can do this on-device. The answer is yes, based on the following:

- **Foundation Models image input (iOS/macOS 27)**: Apple's WWDC26 session "What's new in the Foundation Models framework" says the on-device model now accepts images. You insert an image attachment into the prompt together with text. Accepted types include `UIImage`, `NSImage`, `CGImage`, pixel buffers and file URLs, with "images in any size and aspect ratio" (larger images cost more tokens and latency). The example on-device context size shown is 8,192 tokens.
- **Device support**: every iPhone 16 model supports Apple Intelligence, so it runs the system on-device model. The session does not list devices for image input. Third-party reports of a second, larger on-device model for "higher-end" devices are unconfirmed for the iPhone 16 and for third-party access, and this plan does not depend on that model.
- **Vision document recognition**: `RecognizeDocumentsRequest` (iOS/macOS 26+) runs entirely on-device and returns structured text, lists and tables. A nutrition facts panel is a table.
- **Private Cloud Compute**: from iOS 27, third-party apps can use `PrivateCloudComputeLanguageModel` through Foundation Models: a 32K-token context, no API keys, no cloud cost for developers under 2 million first-time downloads, and a per-user daily allowance (higher with iCloud+). It needs an entitlement, which most likely requires the paid account.
- **Third-party models**: the `LanguageModel` protocol also accepts Anthropic and Google Swift packages and an experimental Chat Completions adapter. They are not used here (user choice). The protocol keeps that door open without code changes upstream of the session.
- **Unverified**: whether guided generation (`@Generable` structured output) works together with image attachments. The pipeline below includes a fallback for that.

Sources: [Apple WWDC26 session 241](https://developer.apple.com/videos/play/wwdc2026/241/), [RecognizeDocumentsRequest](https://developer.apple.com/documentation/vision/recognizedocumentsrequest), [Recognize tables within a document](https://developer.apple.com/documentation/vision/recognize-tables-within-a-document), [Callstack: On-device AI after WWDC 2026](https://www.callstack.com/blog/on-device-ai-after-wwdc-2026-whats-new), [Creuto: Foundation Models in iOS 27](https://creuto.com/foundation-models-framework-ios-27-apps).

## Executive Summary

This plan lets the user create a Food by photographing a product's front and its nutrition panel, instead of typing in label values or relying on regional barcode databases. On iPhone 16 (and Apple silicon Macs), the whole process runs on-device. Vision's document recognition extracts the panel's text and table structure, and the on-device Foundation Models model reads the photos plus that text and produces a structured draft: name, brand, label basis (per serving with weight, or per 100 g/ml), serving sizes and the nutrient values in plan 3's nutrient catalogue. Photos never leave the device by default.

The AI output is never trusted blindly. Deterministic checks in HealthCore (energy vs macronutrients, plausible units and ranges, kJ to kcal conversion) flag suspect fields, and the user always reviews the pre-filled Food form, with flagged fields highlighted, before anything is saved. If the model is unavailable (Apple Intelligence off, model still downloading, or an unsupported device), the flow falls back to the photos shown beside a blank form.

The model sits behind Apple's `LanguageModel` protocol. Private Cloud Compute (larger context, better reasoning) can therefore be enabled with a build flag once the user has a paid developer account, without changing the pipeline. On the Mac, scanning works the Mac way: open panel, drag and drop, paste, and Continuity Camera. A device-run evaluation over the user's own label photos measures accuracy per field.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Foods are created by typing every value | Foods are created from two photos, with a reviewed AI draft | Fast, accurate entry without barcodes |
| No image or AI code | Vision OCR plus on-device Foundation Models pipeline, PCC-ready via `LanguageModel` | Private, offline-capable parsing |
| Food has no image | Additive optional thumbnail (product front, downscaled, external storage) shown in the Foods list | Recognise products at a glance |
| Mac creates Foods only via the form | File > New Food from Photos…, drag and drop, paste, Continuity Camera | Mac-assed input methods |
| No accuracy measurement | Device-run evaluation over user-supplied fixtures, with per-field accuracy | Know how good parsing actually is |

### Background

- Builds on plan 3: `Food` (label basis, serving sizes, nutrient values keyed by catalogue identifiers) and the Food add/edit form. Scanning fills the same value types and form, so a scanned Food is indistinguishable from a typed one apart from its thumbnail.
- The user is in Canada (bundle ID `ca.furrypaws.…`). Canadian panels are bilingual English/French with per-serving values and %DV. US panels are similar. EU/UK panels are per 100 g/ml and often show kJ and kcal. The pipeline must handle all three.
- Plan 2's pattern for paid-account features is reused: a build flag, off by default.
- CI macOS runners are virtual machines without Apple Intelligence, so model inference can't run on CI.
- Plan 4 (HealthKit) is independent of this plan. Scanned Foods are logged and synced like any other.

## Architectural Approach

```mermaid
graph LR
  subgraph Capture
    iOS[iOS: camera two-shot / Photos picker]
    Mac[Mac: open panel · drop · paste · Continuity Camera]
  end
  subgraph Pipeline["LabelScanning package (Apple-only)"]
    OCR[Vision RecognizeDocumentsRequest<br/>text + panel table]
    LM[LanguageModelSession<br/>on-device default · PCC via flag]
    Draft[Structured draft]
  end
  subgraph Core["HealthCore (Linux-tested)"]
    Norm[Normalise units · kJ to kcal · map nutrient names]
    Check[Consistency + plausibility checks]
  end
  Form[Pre-filled Food form<br/>flagged fields highlighted]
  Store[(Food + thumbnail)]

  iOS & Mac --> OCR --> LM --> Draft --> Norm --> Check --> Form -->|user saves| Store
  LM -. unavailable .-> Form
```

### Capture

**Objective**: Get two good photos with platform-standard UI.

- **iOS/iPadOS**: a guided sheet with two steps, Front then Nutrition Panel. Each step uses the system camera (`UIImagePickerController` via a representable, or the SwiftUI camera API if available on iOS 27) or `PhotosPicker`. Each step can be retaken or skipped (skipping the front means name and brand are typed in). Entry points: a scan button in the Foods toolbar and in the "add FoodEntry" food picker.
- **macOS**: File > New Food from Photos… (open panel accepting one or two images), dropping images onto the Foods window, pasting images (⌘V) in the Foods window, and File > Import from iPhone (Continuity Camera, "Take Photo"). With two images, the user assigns which is front and which is panel, using a simple guess (the image whose OCR contains nutrition keywords is the panel) that they can swap.
- Photos stay in memory or temporary storage only during the scan.

### Recognition and Parsing Pipeline

**Objective**: Turn photos into a structured Food draft on-device.

- New Apple-only package `Packages/LabelScanning`, depending on HealthCore. It imports Vision and FoundationModels, not UI frameworks.
- **Step 1, OCR**: run `RecognizeDocumentsRequest` on both images, with automatic language detection covering English and French. Keep the panel's table rows (label text, amount, unit, %DV) and the front's prominent text lines.
- **Step 2, model**: a `LanguageModelSession` with instructions describing the target structure and labelling conventions (per-serving vs per-100, bilingual labels, ignore %DV for amounts, kJ vs kcal). The prompt carries the panel image (and the front image if present) plus the OCR text and table rows as text. If OCR found a well-formed table, prefer sending text and a downscaled image to stay within the on-device context.
- **Structured output**: the target is a `@Generable` draft type (name, brand, net quantity, basis, serving sizes, a list of nutrient name/amount/unit rows, and the model's self-reported uncertain fields).
  - If guided generation works with image attachments, use it directly.
  - Otherwise, use a two-step fallback: the image prompt produces a plain-text transcription of the panel, then a text-only guided-generation call converts it into the draft type.
  - The step that works is decided early in execution and recorded.
- **Model selection**: a small factory returns the on-device `SystemLanguageModel` by default, or `PrivateCloudComputeLanguageModel` when the PCC build flag is on (iOS/macOS, PCC entitlement in the flag's entitlements file). It checks availability (`SystemLanguageModel` availability reasons: not eligible, Apple Intelligence off, model not ready) and reports a typed "unavailable" result instead of throwing.
- **Context budget**: count tokens before sending (the framework's token-count API) and downscale images or drop the front image if the prompt would exceed the model's context size.

### Normalisation and Checks in HealthCore

**Objective**: Make AI output safe through deterministic, Linux-tested rules.

- **Normalisation**: map nutrient row names (English and French synonyms, for example "Lipides", "Glucides", "Sodium", "of which sugars") to catalogue identifiers. Convert units into canonical units (g/mg/µg; kJ to kcal when only kJ is present; when both are present, keep kcal). Parse number formats with decimal commas. Recognise basis phrases ("per 2/3 cup (55 g)", "pour 100 g", "per 100 ml").
- **Checks** that produce per-field flags:
  - energy vs 4/4/9 (carbs/protein/fat) within a tolerance (alcohol and fibre caveats noted);
  - each sub-nutrient no greater than its parent (sugars ≤ carbohydrates, saturated + trans ≤ fat);
  - plausible ranges per 100 g (for example fat ≤ 100 g);
  - serving weight present when the basis is per serving;
  - nutrients the model reported but couldn't map.
- The output is a draft of plan 3's value types plus a set of flags. Nothing here depends on the model.

### Review and Save

**Objective**: The user stays in control, using the existing form.

- The pre-filled plan 3 Food form opens with flagged fields visibly marked (system warning styling with an explanation) and the photos viewable in the form (sheet or Mac inspector) for comparison.
- Saving creates the Food exactly as manual entry would, and stores the front image downscaled (for example longest side ~512 px, HEIC/JPEG) as an additive optional `@Attribute(.externalStorage)` thumbnail on `Food` (a new schema version, CloudKit-safe). The panel image is dropped.
- Cancel discards everything. Undo after saving behaves like any Food insert.
- When the model is unavailable or parsing fails, the form opens blank (OCR may still fill name, brand and obvious fields deterministically if cheap; otherwise blank) with the photos beside it and a short reason (for example "Apple Intelligence is turned off") that links to Settings where the platform allows.
- The Foods list shows thumbnails where present.

### Evaluation Harness

**Objective**: Measure real accuracy on the user's labels.

- A fixtures folder (in the repo, `LabelScanningEvaluation/Fixtures/`) where the user adds pairs of front and panel photos with a small expected-values file per product (name, brand, basis, serving weight, nutrients). Fixtures are committed to the public repo, cropped to the packaging and label, with EXIF/GPS metadata stripped (see Plan Clarifications). A template and instructions (including cropping and metadata-stripping steps) are provided. The user supplies about 10–20 products, including bilingual Canadian panels and at least one per-100 g label if available.
- A test target, or a debug-only in-app runner, that runs the full pipeline on a physical device or an Apple Intelligence Mac. It reports per-field exact or within-tolerance accuracy, flag precision (did flags catch the errors?), latency per scan and the model tier used. Results are written to a report file and attached to the test result.
- It is excluded from CI, which has no Apple Intelligence. CI runs only HealthCore normalisation and check tests, plus LabelScanning unit tests that use a stubbed model returning canned drafts.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Guided generation may not support image prompts**: structured output with attachments is unverified.
    - **Mitigation**: Use the two-step fallback (image to text transcription, then text-only guided generation), chosen after a spike at the start of execution.
- **On-device model accuracy on dense panels**: a small model may misread small print, glare or bilingual layouts.
    - **Mitigation**: Give the model Vision's table output alongside the image, check results deterministically, always require human review, and measure with the evaluation set. PCC is the upgrade path after enrolment.
- **Context window (around 8K on-device)**: two large images plus OCR text may not fit.
    - **Mitigation**: Count tokens, downscale or crop, prefer the OCR table text, and drop the front image from the model prompt when needed (its text already comes from OCR).
- **Model availability**: Apple Intelligence may be off, still downloading, or the region or language unsupported.
    - **Mitigation**: Detect availability up front and fall back to the blank form with photos, and explain why.
- **PCC entitlement and limits**: the entitlement likely needs the paid account, and the per-user daily allowance may run out.
    - **Mitigation**: A build flag that is off by default. Handle "limit reached" by falling back to on-device.
</details>

<details>
<summary>Implementation Risks</summary>

- **No inference on CI or the Linux VM**: the most important behaviour is only testable on the user's devices.
    - **Mitigation**: Keep deterministic logic in HealthCore (tested on Linux and CI), stub the model in LabelScanning tests, and report the device evaluation as **unverified** until the user runs it with fixtures.
- **Fixture photos are committed to a public repo**: label photos may show the user's surroundings, and phone photos embed GPS location in EXIF.
    - **Mitigation**: Document cropping guidance and require stripped metadata. A unit test fails CI if any fixture has GPS EXIF data. The user reviews each photo before committing. Git history keeps anything that is pushed, so the check must pass before push, not after.
</details>

## Success Criteria

### Primary Success Criteria

1. HealthCore normalisation and check tests pass on Linux. They cover English, French and per-100 g examples, kJ-only and kJ+kcal panels, decimal commas, every consistency rule and basis-phrase parsing.
2. LabelScanning unit tests pass on CI using a stubbed model. They cover the pipeline flow, the unavailable-model fallback, context-budget downscaling and the PCC flag selection logic.
3. With CloudKit and PCC flags off, the default build contains no PCC entitlement, and photos are never sent off-device (no network calls in the pipeline).
4. The UI smoke test reaches the scan entry points on iOS and macOS. With the model stubbed via a launch argument, a scan produces a pre-filled form that saves a Food with a thumbnail. Screenshots of the entry points and of the pre-filled form with a flagged field, and a screen recording of the stubbed scan flow, are embedded in the plan's PR description.
5. The evaluation harness runs on the user's iPhone 16 against their fixtures and produces a per-field accuracy report. Until the user runs it, this is reported as **not yet run**.
6. No barcode or UPC code and no third-party dependencies are added.

## Self Validation

1. On Linux, run `swift test` in `Packages/HealthCore` and confirm exit code 0 with normalisation and check tests present.
2. Run `grep -rniE 'barcode|upc|ean13|VNDetectBarcodes' Packages HealthTracker` and confirm there are no matches. Run `grep -rnE 'URLSession|import Network' Packages/LabelScanning` and confirm there are no matches.
3. Grep for `@Generable` and the model factory, and confirm the PCC model is referenced only under the build-flag compilation condition. Parse the entitlements plists and confirm PCC entitlements exist only in the flagged file.
4. Run `actionlint` on the workflow and confirm the evaluation target is not in the CI scheme. Push the branch, confirm CI passes with `gh run watch`, and inspect failures with `gh run view --log-failed`.
5. Download the CI `.xcresult` artifacts and check the smoke test's screenshot of a pre-filled form with a flagged field. Upload the exported `ui-media` screenshots and video to the PR description with `gh pr edit --attach`, per the POST_EXECUTION hook.
6. Confirm the fixture metadata test exists and passes. Run it against a deliberately GPS-tagged sample, kept out of the repo, and confirm it fails.
7. Confirm the fixtures template and README instructions (including cropping and metadata stripping) exist, and state clearly that real-device accuracy has not been measured until the user adds fixtures and runs the evaluation.

## Documentation

Yes:

- **README.md**: a "Label scanning" section covering how it works (on-device, no barcodes), privacy (photos stay on-device; only the front thumbnail is kept and synced), requirements (Apple Intelligence on), the PCC build flag, and how to add fixtures (crop, strip metadata, review before committing to the public repo) and run the evaluation on a device.
- **CLAUDE.md**:
  - Scanning code lives in LabelScanning, and its rules in HealthCore.
  - Never auto-save AI output; always go through review.
  - No barcode/UPC features.
  - No network in the pipeline unless a flagged model tier is chosen.
  - Model tiers are added via the `LanguageModel` protocol only.

## Resource Requirements

### Development Skills

Vision document recognition; Foundation Models (sessions, multimodal prompts, guided generation, availability, token counting, PCC); SwiftUI camera and photo pickers, Mac drag and drop, paste and Continuity Camera; nutrition label formats (Canada bilingual, US, EU/UK); SwiftData external storage.

### Technical Infrastructure

- Apple frameworks only: Vision, FoundationModels, SwiftUI, PhotosUI, SwiftData. No new third-party dependencies.
- An iPhone 16 with Apple Intelligence enabled (the user's) and/or an Apple silicon Mac for evaluation.
- 10–20 real label photo pairs with expected values, supplied by the user.

### External Dependencies

- Apple Developer Program enrolment (later) for the PCC entitlement, if the user wants the cloud tier.

## Integration Strategy

Produces plan 3's Food value types and reuses its Food form, and adds one additive schema field (thumbnail). It has no dependency on plan 4. Scanned Foods flow to Health through plan 4 when logged.

## Notes

- Out of scope: barcodes and UPCs; OpenRouter or other third-party AI; ingredient lists and allergens; duplicate-Food detection or merging; re-parsing saved Foods; live camera text overlays.
- Plans 2 and 3 must be complete before this plan runs.

### Change Log

- 2026-12-03: Refined. Fixtures are committed (cropped) to the public repo, with a CI test that blocks GPS EXIF metadata, and the PR shows scan UI screenshots and a stubbed-flow video.

## Dependency Diagram

```mermaid
graph TD
    001[Task 01: Label normalisation] --> 002[Task 02: Label checks]
    002 --> 004[Task 04: Model pipeline]
    003[Task 03: LabelScanning package and OCR] --> 004
    004 --> 005[Task 05: App scan service and PCC flag]
    004 --> 010[Task 10: Evaluation harness]
    005 --> 006[Task 06: Review form]
    006 --> 007[Task 07: iOS capture]
    006 --> 008[Task 08: Mac scan inputs]
    001 --> 008
    007 --> 009[Task 09: Scan UI test]
    008 --> 009
    007 --> 011[Task 11: Documentation]
    008 --> 011
    010 --> 011
    006 --> 012[Task 12: Food thumbnail schema]
    009 --> 012
    011 --> 012
```

## Execution Blueprint

**Validation Gates:**
- Reference: `.ai/strikethroo/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Deterministic rules and OCR package
**Parallel Tasks:**
- ✔️ Task 01: Normalise scanned label values in HealthCore
- ✔️ Task 03: LabelScanning package with Vision document OCR and the fixture metadata test

### ✅ Phase 2: Checks
**Parallel Tasks:**
- ✔️ Task 02: Consistency and plausibility checks that flag suspect fields (depends on: 01)

### ✅ Phase 3: Model pipeline
**Parallel Tasks:**
- ✔️ Task 04: Foundation Models parsing pipeline with availability, context budget and tier selection (depends on: 02, 03)

### ✅ Phase 4: App service and evaluation
**Parallel Tasks:**
- ✔️ Task 05: App scan service, stubbed scanner and the PCC build flag (depends on: 04)
- ✔️ Task 10: Device-run evaluation harness, expected values and fixture template (depends on: 04)

### ✅ Phase 5: Review
**Parallel Tasks:**
- ✔️ Task 06: Review form with flagged fields, photos and the unavailable fallback (depends on: 05)

### ✅ Phase 6: Capture
**Parallel Tasks:**
- ✔️ Task 07: iOS guided two-shot capture and scan entry points (depends on: 06)
- ✔️ Task 08: Mac scan inputs: open panel, drop, paste and Continuity Camera (depends on: 01, 06)

### ✅ Phase 7: Verification and documentation
**Parallel Tasks:**
- ✔️ Task 09: UI test for the stubbed scan flow on iOS and macOS (depends on: 07, 08)
- ✔️ Task 11: Document label scanning in README and CLAUDE.md (depends on: 07, 08, 10)

### ✅ Phase 8: Food thumbnail (was blocked until plan 4 merged)
**Parallel Tasks:**
- ✔️ Task 12: Food thumbnail: new schema version, stored front image, Foods list thumbnails (depends on: 06, 09, 11). Blocked until plan 4 (#23) merges; then rebase on main and add SchemaV4 after SchemaV3.

### Post-phase Actions
After each phase: commit. Push after phases 3, 6 and 7 at least and confirm CI, because Apple-only code compiles only on CI.

### Execution Summary
- Total Phases: 8
- Total Tasks: 12

## Execution Summary

**Status**: ✅ Completed. Scanning accuracy on a device is not measured yet, and the expected values are drafts to check against the labels.
**Completed Date**: 2026-12-04

### Results
All 12 tasks are complete on branch `feature/05--ai-nutrition-label-scanning` (PR #25). Deliverables:
- **HealthCore** (Linux-tested):
  - `ScannedLabel`, the raw reading.
  - `LabelNormalizer`: English and French names, decimal commas, fractions, `<1`, g/mg/µg, kJ to kcal, salt to sodium, and basis phrases including bilingual ones.
  - `LabelChecker` flags: energy vs 4/4/9, parts above their parent, impossible per-100 g values, a missing serving weight, unrecognised rows, and fields the model was unsure of.
  - `NutritionPanelDetector`, which guesses which photo is the panel.
- **New `LabelScanning` package** (Apple-only, no UI frameworks, no networking):
  - `DocumentReader` (Vision documents, falling back to text recognition);
  - `FoundationModelLabelReader` over any `LanguageModel` (guided generation with images, then transcribe-then-generate);
  - `PromptBudget`, `ModelTierSelector` and `LabelScanner`;
  - `LabelImage.thumbnailJPEG`.
- **HealthStore `SchemaV4`**: `Food.thumbnailData` (`@Attribute(.externalStorage)`, optional), with a lightweight V3→V4 stage. V2 and V3 are kept.
- **App:**
  - `LabelScanService` with a stub mode for UI tests;
  - the food form's flags, photo inspector and unavailable notice;
  - the iOS guided two-shot capture;
  - Mac scanning through File > New Food from Photos… (⇧⌘O), drop, paste and Continuity Camera, with a panel guess and Swap;
  - Scan Label in Foods and in the Log's food picker;
  - Foods list thumbnails;
  - the `HEALTHTRACKER_PCC` build flag and its entitlement files.
- **Evaluation:** four fixture products with **draft** expected values, a template, a GPS metadata check, and a device-only evaluation (`LABEL_SCANNING_EVALUATION=1`).
- **CI:** the existing macOS job also runs the LabelScanning tests. Run 47275101836 on 6553eeb (after merging main with PRs #38 and #41) passed every job (Linux, iOS Simulator, macOS).
- **Docs:** README "Label scanning" and CLAUDE.md conventions.

### Noteworthy Events
- **How it was run:** phases 1 to 7 ran before plan 4 merged. Phase 8 waited for it. Plan 4's branch, then main (after plan 4's squash merge, PR #31 and the undo rework in PR #38), were merged in with normal merges. After #38, Food's `UndoValues` include `thumbnailData`, so undoing a food's deletion restores its thumbnail.
- **Merge with plan 4:** the entitlement selection now covers CLOUDKIT × PCC × platform. Every iOS file carries plan 4's HealthKit keys, there is a new `HealthTracker-HealthKit-PCC-iOS.entitlements`, and `HealthTracker-PCC.entitlements` was renamed `HealthTracker-PCC-macOS.entitlements`. UI tests adopted plan 4's `launchApp(arguments:)`.
- **Deviations from the plan:**
  - Mac Continuity Camera uses SwiftUI's `ImportFromDevicesCommands` and `importsItemProviders` instead of an AppKit representable.
  - `EvaluationTests` lives in the LabelScanning test target.
  - No screen recording of the scan flow: XCTest has no recording API for `xcodebuild test`. The PR shows screenshots.
- **CI issues found and fixed:**
  - Vision OCR throws `unknownError` on GitHub's virtual Macs. The OCR fixture test is a known issue when `CI` is set.
  - On macOS, a toolbar action that sets state the view only passes on as a binding doesn't re-render the view, so the sheet isn't presented (issue #34). FoodsView, EntryForm and FoodForm now read their presentation state in their bodies (an interim no-op `onChange`, to become PR #41's `.observes(_:)` once it is on main). The Mac scan test taps the toolbar button, and a separate Mac test covers File > New Food from Photos….
- **Demo Readiness fixes:**
  - The Mac capture sheet's "Choose from Photos…" and "Swap Front and Panel" buttons were truncated. Swap now has its own row, and the folder button is "Choose Files…".
  - The stub's sample photos were flat colour blocks. They are now a drawn can front and a Nutrition Facts panel, so the thumbnail and photo screenshots look like a real scan.
- **Code review gate result** (verbatim, with the reviewer's long stdout elided): `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. ... codex/cursor/gemini/copilot/opencode: Harness executable ... was not found on PATH.","codeReview":"Failed; No reviewer performed a certified review. ..."}`. The headless reviewer was blocked from writing its readiness file, as for plan 4. Before running it, the review base in `review/base-commit.json` was moved from c895925 to main's head (b77c594), so that a review would cover only this plan's diff and not plan 4's.
- **Independent review:** a sub-agent review, not certified by the gate, found 3 minor defects and 1 info note. All were acted on:
  1. "0,125" was parsed as 125 (thousands) instead of 0.125. A leading 0 now means a decimal comma.
  2. "Calories from Fat" on older US labels matched fat. It is now ignored.
  3. A bilingual serving with its amount printed only after the second language lost the amount. The amount is now carried over.
  4. (Info) Task 12 and Phase 8 bookkeeping, updated here.

### Necessary follow-ups
- Check the four fixtures' draft `expected.json` values against the physical labels, then set `"status": "verified"`. The soup's carbohydrate (6 g or 8 g) is blurry in the photo.
- Run the evaluation on an Apple Intelligence Mac or iPhone (`LABEL_SCANNING_EVALUATION=1`), and record per-field accuracy and which reading strategy ran (whether guided generation accepts images is still unknown).
- Run the OCR fixture test on a real Mac. It can't pass on CI.
- Build with `HEALTHTRACKER_PCC = YES` on a paid account, and confirm the entitlement key `com.apple.developer.private-cloud-compute`. It comes from Apple's developer forums and is unverified.
- Exercise the real camera, photo library, drop, paste and Continuity Camera paths, and the Log's Scan Label entry, on devices. The UI test covers only the stubbed path.
- Check the Foods thumbnail syncs through CloudKit once iCloud is on (an external-storage asset).
