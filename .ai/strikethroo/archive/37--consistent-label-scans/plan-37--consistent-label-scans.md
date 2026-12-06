---
id: 37
summary: "Make label scans of the same photos give the same result, with the name in the app's language, and measure it by scanning each fixture several times"
created: 2026-12-05
---

# Plan: Consistent Label Scans

## Original Work Order

From issue #163, "Inconsistent scan results with the same photos":

> I ran the Broccoli & Cheese Fixture scan 3 times, and got different results, including one in French. Anything we can do about that? At the least, prioritize matching the language the app itself is in?

The issue attaches `soup.json`, a backup of the three foods those scans saved (see Background).

## Plan Clarifications

| Question | Answer |
| --- | --- |
| Which language should a scan prefer? | User (issue #163): the language the app itself is in. Auto-resolved from the code: the app has no localizations (no `.xcstrings` or `.lproj`), so that is English today. The scanner reads it from the app bundle's preferred localization instead of hard-coding English, so a future French localization switches it with no further change. The device's language isn't used, because the user asked for the app's. |
| What makes the same photos read differently? | Auto-resolved from the code: `FoundationModelLabelReader` calls `LanguageModelSession.respond` without `GenerationOptions`, so the model samples its output at random on every scan. The prompt and photos are the same each time: `PromptBudget` is deterministic, and Vision OCR is assumed to be (the repeat evaluation checks this). A second, smaller source: when the request with photos throws, the reader falls back to transcribing first, which can read differently. |
| How should the output be made repeatable? | Auto-resolved: greedy sampling (`GenerationOptions(sampling: .greedy)`) on every model request the label reader makes. Copying a label has one right answer, so random sampling adds nothing, and greedy needs no seed to store. A seeded random mode would also repeat, but adds a value to choose and keep. |
| Does the same apply to Private Cloud Compute? | Assumption: yes, the same options go to the PCC model, because it uses the same reader. Whether Apple's server honours greedy sampling repeatably is unverified: the default build has no PCC, and PCC needs a paid account. |
| What about the OCR languages? | Auto-resolved: `DocumentReader` already recognises English and French (bilingual Canadian labels need both, for rows like "Lipides"). The app's language moves to the front of `recognitionLanguages`, and the other of English and French follows. Automatic language detection stays on, as plan 5 tested it on the fixtures. |
| How is success measured, and where? | Auto-resolved from `docs/mac-vm.md` and `DocumentReaderTests`: Foundation Models doesn't run in a VM, and Vision OCR throws on virtual Macs, so neither CI nor the UTM Mac VMs can scan a real photo. The opt-in evaluation (`LABEL_SCANNING_EVALUATION=1`) gains a repeat check: it scans each fixture 3 times, the number the user tried, and reports whether the OCR text and the drafts were identical. Only a real Apple silicon Mac with Apple Intelligence can run it, so the result is **unverified** until the user runs it. |
| Is backwards compatibility needed? | Auto-resolved: no. Nothing stored changes: no schema, backup format or saved food changes, and foods already saved keep their names. A scan after this change may read differently from one before it. |
| Does Rescan still help once scans repeat? | Assumption: yes. Rescan exists for failed scans and scans taken on another device (README, Barcodes). With greedy sampling, rescanning the same photos with the same model gives the same draft, so it no longer gives "another try" at a misread. A misread is fixed in the review form, as it is now. |
| Should a name in the wrong language be flagged? | User (2026-12-05): no check for now; measure first. Greedy sampling and the clearer prompt may still give a French name on some labels, now every time; the repeat evaluation shows whether that happens. A flag in the review form, or replacing the name with a front line in the app's language, was considered and not chosen. |
| Should this plan also fix what the scans got wrong? | User (2026-12-05): no, consistency only. The three scans also disagreed on the brand ("Family Recipe" or "JUST"; the label says Just Soup) and read Calories only once (as 52, not 50), and none read trans fat or sugars. Greedy sampling makes these consistent, but not right. Accuracy work goes to the follow-up issue #175, filed from `soup.json`; the implementer posts the repeat evaluation's report there as a comment (Self Validation). |
| Does the brand follow the app's language too? (refinement after answers) | Auto-resolved from the front photo and the user's answers: yes, when the brand itself is printed in two languages ("Just Soup" and "Juste de la Soupe"), the instructions ask for the app language's form. That is the language preference the user asked for. Whether "Family Recipe" is the brand at all is accuracy, so it goes to #175, not here. |
| What counts as "the same photos"? (refinement after answers) | Auto-resolved from `ImageImport` and `ScanPhotoData`: the same image data. Scan Label reads photos decoded in memory at up to 4096 px, while a barcode scan read in the background, and its Rescan, read the stored 2048 px JPEGs. A new photo of the same package is different data too. So the same product can still read differently along two paths, or from two photos. That is expected, and not in scope. The evaluation loads the fixture files the same way every run. |
| What must the report record for #175? (refinement after answers) | Auto-resolved from #175's to-do list, which asks for the report to judge which errors remain: the accuracy table it already has, plus the macOS version and model tier. Greedy output is only repeatable for one model version, so a later run on a newer OS needs to be told apart. |
| Does this overlap other plans or PRs? | Auto-resolved, see Notes: PR #144 (plan 19, recipe import) edits the same LabelScanning files; PR #156 changes how a barcode label check is applied, which uses the same scanner. Plans 36 to 41 were checked after the answers came in: none changes the scanner, the reader or the evaluation (see Notes). No required order. |

## Executive Summary

Scanning the same two photos three times gave three different foods: different names (one in French), different brands, and Calories present only once. The cause is in the model call: the label reader lets Apple's model sample its answer at random. This plan turns that off with greedy sampling, so the same photos and the same model give the same draft every time.

It also tells the model which language to answer in: the app's language, read from the app bundle (English today, as the app isn't localized). The instructions name that language for the product name, a brand printed in two languages, and the basis text, and OCR lists that language first. Only the label reader, the OCR request and the evaluation change; normalisation, checks, the review form and stored data don't.

Success is measured by scanning each fixture 3 times with the real model and checking the results match. That needs Apple Intelligence on a real Mac, which neither CI nor the Mac VMs have, so it stays **unverified** until the user runs the evaluation. Its report goes on #175, the accuracy follow-up, which starts from it. CI checks the deterministic parts: the language choice, the report's comparison, and that the code builds. Per the user's answers, the plan doesn't change accuracy or check the name's language.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Every model request uses default, random sampling. | Every label-reading request uses greedy sampling. | The same photos give the same draft (#163). |
| The instructions and the name's guide say "English if the label is bilingual". | The instructions name the app's language for the name, the brand when it is printed in two languages, and the basis text. | The user asked for the app's language. English today, the app's localization later. |
| OCR lists English then French. | OCR lists the app's language first, then the other of English and French. | Matches the language preference. |
| The evaluation scans each fixture once and reports accuracy. | It scans each fixture 3 times and also reports whether the OCR text and the drafts matched across runs. | A repeatable success measure. |

### Background

- `soup.json` (issue #163) holds three foods from scanning the `just-soup-broccoli-cheese` fixture: names "Broccoli & Cheese", "BROCCOLI ET FROMAGE" and "BROCCOLI & CHEESE"; brands "Family Recipe", "JUST" and "JUST"; energy 52 kcal in one and missing in two. All three agree on serving (1 cup, 250 mL) and the other nutrients, and none have trans fat or sugars. The fixture's `expected.json` (still `draft`) says "Creamy Broccoli & Cheese", "Just Soup", 50 kcal.
- The front photo prints "CREAMY BROCCOLI & CHEESE" and "CRÈME DE BROCOLI ET FROMAGE" in similar type, and "Family Recipe / Recette Familiale" above them. OCR passes the front's 10 largest lines to the model, both languages included.
- `LabelScanner` runs OCR, then each model tier in turn (PCC first when built in, then on-device) through `FoundationModelLabelReader`, then HealthCore's `LabelDraftBuilder`. The same scanner serves Scan Label, barcode scans of new foods, and barcode label checks.
- Plan 5 (archived) built this pipeline. Its evaluation (`EvaluationTests`) runs only with `LABEL_SCANNING_EVALUATION=1` on a Mac with Apple Intelligence, and no run has been recorded ("scanning accuracy is **not measured**", fixtures README).
- Apple documents greedy sampling as always picking the most likely token, so the same prompt gives the same output from the same model. A model update in an OS release can still change the output.
- Repeatable means the same image data in, the same draft out. Scan Label and background barcode scans feed the scanner different encodings of a photo (see Plan Clarifications), and plans 38 and 39 don't change that: plan 38 keeps pending scans at 2048 px, and plan 39's Mac barcode camera only adds another way to take the photos.

## Architectural Approach

```mermaid
flowchart LR
    App["LabelScanService<br/>app language from Bundle"] --> Lang["HealthCore: ScanLanguage<br/>OCR order, language name"]
    Lang --> OCR["DocumentReader<br/>app language first"]
    Lang --> Reader["FoundationModelLabelReader<br/>instructions name the language<br/>greedy sampling"]
    OCR --> Reader
    Reader --> Core["HealthCore normalisation and checks<br/>(unchanged)"]
    Eval["EvaluationTests<br/>each fixture × 3, agreement report"] -.-> App
```

### The Scan Language

**Objective**: Decide, in Linux-testable code, which language a scan prefers and how OCR orders its languages.

- A small HealthCore type takes a language identifier (such as "en" or "fr-CA") and gives the language's English name for the prompt ("English", "French") and the OCR language order: that language first, then whichever of English and French isn't it. A language other than English or French still comes first, followed by English and French.
- `LabelScanner` (and `DocumentReader`) take this language as a parameter. `LabelScanService` passes the app bundle's first preferred localization; the evaluation passes English. Passing it in keeps the package free of app assumptions and makes it testable.
- HealthCore tests cover English, French, a regional French identifier and an unrelated language.

### Repeatable Model Output

**Objective**: The same photos and model give the same draft (#163).

- Every `respond` call in `FoundationModelLabelReader` passes greedy `GenerationOptions`: the request with photos, and both requests of the transcribe-first fallback. The text-only path does too.
- The fallback stays as it is. The evaluation records which strategy each run used, so a run that fell back is visible.
- `ScanModel.onDevice()` and the PCC model in `LabelScanService` use the same reader, so both get the options without other changes.

### The App's Language in the Prompt

**Objective**: Prefer the app's language for the name (the user's request).

- The reader's instructions name the scan language: give the product name in it, choose that language's text when the front prints the name or the brand in two languages, and give the basis as printed in it. Nutrient rows keep "use the English name", because HealthCore's matcher accepts English and French either way.
- The `name` guide's fixed "English if the label is bilingual" changes to point at the language the instructions name.
- No HealthCore normalisation changes, and no check of the name's language afterwards (user's answer: measure first).

### The Repeat Evaluation

**Objective**: A repeatable measure of consistency, run where Apple Intelligence exists.

- The evaluation scans each fixture 3 times with the same scanner. `LabelScanner` doesn't return its OCR text, so the evaluation also reads each photo with `DocumentReader` on every run. It keeps its accuracy table for the first run, and adds per product: whether the OCR text matched across runs, whether the drafts were identical, the strategy of each run, and for a mismatch which fields differed and their values.
- The summary adds "Products with identical drafts across runs: N/M".
- The report's header adds the macOS version, next to the model tier it already names, so #175 can tell runs on different model versions apart.
- The time limit grows to fit three runs of every fixture.
- The comparison is written so the stubbed `LabelScannerTests` can check it with a stub reader that answers differently on each call, so CI covers the reporting even though it can't run the real model.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Greedy is consistent, not correct**: a misread now repeats on every scan instead of sometimes.
    - **Mitigation**: the user still reviews every draft, and the checks still flag suspect values. The repeat evaluation reports accuracy alongside agreement, so a drop in accuracy shows. Accuracy work is in #175 (user's answer).
- **Greedy output can loop or truncate** in free text (the transcribe-first fallback's first step).
    - **Mitigation**: guided generation bounds the structured requests. The evaluation records the strategy, so a fallback that misbehaves shows in the report.
- **OCR may not be deterministic**, which would leave some variation.
    - **Mitigation**: the evaluation reports OCR agreement separately from draft agreement, so the source is clear.
- **PCC may not honour greedy sampling repeatably**.
    - **Mitigation**: recorded as unverified; the default build has no PCC.
</details>

<details>
<summary>Implementation Risks</summary>

- **Nothing here can be run end to end in CI or the Mac VMs**.
    - **Mitigation**: the language choice is tested on Linux, the reporting with stubs on CI, and the PR says plainly that the real scan is unverified. The evaluation's report goes on #175, where the user is asked to run it if no one has.
- **Overlap with PR #144** (recipe import) in `FoundationModelLabelReader.swift`, `LabelScanner.swift` and `ModelSelection.swift`.
    - **Mitigation**: the changes are small and in different lines; whichever lands second rebases.
</details>

## Success Criteria

### Primary Success Criteria

1. Every model request the label reader makes uses greedy sampling.
2. The instructions name the app's language for the product name, and OCR lists that language first; with today's app that is English.
3. HealthCore tests for the scan language pass on Linux, and the LabelScanning tests (including the stubbed repeat-report test) pass on CI.
4. Run by the user on an Apple Intelligence Mac, the evaluation shows identical drafts across 3 runs for every fixture, and an English name for `just-soup-broccoli-cheese`. **Unverified** until then; the PR says so.
5. #175 has a comment with the repeat evaluation's report, including the macOS version. Until someone has run it on a real Mac, #175 has a comment asking the user to run it, with the exact command, and the PR says the report is still to come.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` and confirm the new scan-language tests and all others pass.
2. Run `scripts/mac-vm/run.sh packages` (or wait for CI) and confirm the LabelScanning tests pass, including the stubbed test where a stub reader returns different drafts and the report lists the differing fields. Confirm the evaluation suite is skipped, as expected without the environment variable.
3. Search `FoundationModelLabelReader.swift` and confirm every `respond(` call passes the greedy options, and that no hard-coded "English if the label is bilingual" remains outside the nutrient-row instruction.
4. Read the generated instructions for "en" and "fr" (from a unit test or the stub) and confirm they name English and French.
5. Push and confirm CI passes.
6. Post the repeat evaluation's report (`LabelScanningEvaluation/latest-report.md`, from `LABEL_SCANNING_EVALUATION=1 swift test --package-path Packages/LabelScanning --filter Evaluation`) as a comment on #175, the accuracy follow-up. Only a real Apple Intelligence Mac can produce it, so if no one has run it yet, comment there asking the user to run that command and paste the report, and say so in the PR. Link #175 from the PR with `Refs:`.
7. In the PR, list as unverified: real-model consistency, the French-name fix, OCR determinism, and PCC. Say that scans of the same product along different paths (Scan Label and a background barcode scan) can still differ, because their image data differs.

## Documentation

- README, Label scanning: one sentence that the same photos give the same draft, and that the name is read in the app's language when a label is bilingual.
- `LabelScanningEvaluation/Fixtures/README.md`, Running the evaluation: the evaluation scans each product 3 times and reports whether the results matched.
- No AGENTS.md exists. CLAUDE.md needs no change.

## Resource Requirements

### Development Skills

Foundation Models (`GenerationOptions`, sampling modes, guided generation); Vision text recognition options; Swift Testing.

### Technical Infrastructure

Xcode with the iOS and macOS 27 SDKs (CI or the `utm-mac-1` VM) for LabelScanning; Linux for HealthCore. A real Apple silicon Mac with Apple Intelligence for the evaluation (the user's). No new dependencies.

## Integration Strategy

The change stays inside the scan pipeline: HealthCore gains the scan-language type, LabelScanning's reader, OCR request and evaluation change, and `LabelScanService` passes the app's language. No schema, backup, sync, UI or stored-data change, so Scan Label, barcode scans and label checks all benefit without other edits.

## Notes

### Ordering With Other Plans

- **No required order (whichever lands second rebases):**
  - plan 19 / PR #144 (recipe import): adds `recipeReader` to `ScanModel` and a `FoundationModelRecipeReader` with the same random sampling. This plan doesn't change the recipe reader; plan 19 may adopt greedy sampling too, but that is its call.
  - PR #156 (keep nutrients a label check didn't read): changes how a check is applied, in `LabelCorrection` and `PendingScans`, not the scanner. Label checks become repeatable once this plan lands.
  - plan 38 (full-size photos and kept nutrition panels): changes `LabelImage.thumbnailLongestSide` and the default JPEG quality in `LabelImage.swift`, which this plan doesn't touch, and keeps pending scans at 2048 px, so the scanner's input doesn't change. The panel it keeps on a food isn't read again by the scanner.
  - plan 39 (Mac barcode camera): changes `MacCamera` and `BarcodeCaptureSheet` in the app. The photos it takes go through the same scanner.
  - plan 41 (bundled data out of the watch app): restructures HealthCore's `Package.swift`. The scan-language type is plain HealthCore code with no resources, so it stays in `HealthCore`, and the watch can link it at no cost.
- **Not affected:** plans 36 (zip backups) and 40 (sharing recipes). This plan stores nothing new.

### Out of Scope

Accuracy changes to the prompt beyond the language (user's answer; #175), a check of the name's language (user's answer), the recipe reader, any UI change, running the evaluation in CI, and an app-hosted evaluation on iPhone.

### Change Log

- 2026-12-05: Created from issue #163 and its `soup.json`.
- 2026-12-05: Refinement review. Narrowed "the app's language" to the app bundle's preferred localization (English today) and recorded why not the device language; made the scan language a parameter passed to the scanner so HealthCore tests it on Linux; separated OCR agreement from draft agreement in the evaluation, so a remaining variation points at its source; added a stubbed CI test for the repeat report; recorded the Rescan consequence and the transcribe-first fallback as a second source of variation; listed PR #144's file overlap; noted that the evaluation reads OCR itself, as the scanner doesn't return it.
- 2026-12-05: Recorded the user's answers: no name-language check for now (measure first), and consistency only, with accuracy work in follow-up #175. Self Validation and Success Criteria now post the repeat evaluation's report to that issue; dropped the B/C contingencies (plan 24 ordering, flag UI) and the separate "run the evaluation" issue. No Open rows remain.
- 2026-12-05 (refinement after answers): Lined the brand up across the sections: the Current/Target table asked for a bilingual brand in the app's language, but the design didn't, so the design now does and "Family Recipe" stays with #175. Defined "the same photos" as the same image data, since Scan Label and background barcode scans encode photos differently. Added the macOS version to the report for #175. Let Success Criterion 5 be met before a real-Mac run by asking for the run on #175, as Self Validation already did. Checked plans 36 to 41: no file or behaviour conflicts, now listed in Ordering. The user's decisions are unchanged, and no Open rows were added.

## Task Dependencies

```mermaid
graph TD
    001[Task 001: Scan language in HealthCore] --> 002[Task 002: Greedy sampling and the app's language]
    002 --> 003[Task 003: Repeat evaluation]
    002 --> 004[Task 004: Documentation]
    003 --> 004
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Scan Language
**Parallel Tasks:**
- ✔️ Task 001: Scan language in HealthCore

### ✅ Phase 2: Scanner
**Parallel Tasks:**
- ✔️ Task 002: Greedy sampling and the app's language in the scanner (depends on: 001)

### ✅ Phase 3: Evaluation
**Parallel Tasks:**
- ✔️ Task 003: Repeat evaluation (depends on: 002)

### ✅ Phase 4: Documentation
**Parallel Tasks:**
- ✔️ Task 004: Documentation (depends on: 002, 003)

### Post-phase Actions

### Execution Summary
- Total Phases: 4
- Total Tasks: 4

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-05

### Results
- HealthCore `ScanLanguage`: the scan language's English name and OCR order (that language, then the other of English and French), with Linux tests.
- `FoundationModelLabelReader`: greedy sampling (`GenerationOptions(samplingMode: .greedy)`) on all four `respond` calls; instructions name the scan language for the name, a bilingual name or brand, and the basis; the `name`, `brand` and `basis` guides point at it.
- `LabelScanner(models:pageReader:language:)`, `DocumentReader(language:)` and `LabelReaderInput.language`; `LabelScanService.scanLanguage` reads the bundle's preferred localization (skipping `Base`).
- Repeat evaluation: the `RepeatScans` test helper, `EvaluationTests` scanning each fixture 3 times with OCR and draft agreement, differing fields, the macOS version and a 90-minute limit; stubbed CI tests for the language hand-off, the instructions and the comparison.
- README and fixtures README updated.

### Noteworthy Events
- The tasks were small and sequential, so they were implemented in this session rather than by dispatched sub-agents.
- The macOS 27 SDK deprecates `GenerationOptions(sampling:)` in favour of `init(samplingMode:)`; the first VM build failed on that warning-as-error and was fixed.
- Code review gate: `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. [...] codex, cursor, gemini, copilot, opencode: harness executable not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped."}` (the claude harness was refused permission to write its readiness file; the other harnesses aren't installed).
- Independent review (fresh subagent on `git diff origin/main...HEAD`):
  - Fixed: Markdown cells in the repeat report now escape `|`.
  - Ignored: "`samplingMode:` doesn't exist, use `sampling:`". The SDK has it, and `sampling:` is the deprecated form.
  - Ignored: `ImageImport.looksLikePanel` still uses `DocumentReader()` with English. It only guesses which photo is the panel, and English matches today's app.
  - Ignored: bare codes such as `zh` may need a script for Vision. The app has no localizations, so this can't happen yet.
  - Ignored: a French basis depends on `LabelBasisParser` accepting "pour" and "par". It already does.

### Necessary follow-ups
- Run the repeat evaluation on an Apple Intelligence Mac and post its report on #175 (requested there).
- If the app is localized beyond English and French, check Vision accepts the bare language code.
