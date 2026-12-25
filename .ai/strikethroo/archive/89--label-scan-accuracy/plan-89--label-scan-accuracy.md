---
id: 89
summary: "Improve label scan accuracy: check the model's nutrient rows against the OCR text and use the OCR's value (flagged), flag names and brands that use words not on the package, take real product names out of the model's instructions, and record each evaluation run so every miss can be traced and replayed in CI"
created: 2026-12-22
---

# Plan: Label Scan Accuracy

## Original Work Order

> See the report I posted at https://github.com/deviantintegral/healthtracker/issues/175. Use /st-create-plan to plan out and open a PR (do not merge yet) on how to improve this.

Issue #175 is "Improve label scan accuracy (brand, Calories, missing nutrients)". The report is its comment of 2026-12-22: the label scanning evaluation, run on macOS 27.3.1 with the on-device model, 3 scans of each of the 5 fixtures.

## Plan Clarifications

The user answered these on 2026-12-22, one at a time, and then approved the scope. Rows marked "refinement" come from the refinement on the same day: the user answered two more questions and approved the auto-resolved fixes.

| Question | Answer |
| --- | --- |
| Nutrient values went wrong with none flagged. How should nutrient rows be fixed? | User: HealthCore parses the nutrient rows from the OCR text. Where an OCR line clearly states an amount, it fills a value the model left out and replaces a model value that disagrees, and flags that field. Nothing is estimated, and the scan still only pre-fills the form. Rejected: flagging without changing the value; changing only the model's instructions. |
| The report has no OCR text or raw model rows, and only the user's Apple Intelligence Mac can run the evaluation. How does the plan get that data? | User: two runs, one plan. The evaluation first saves each fixture's OCR text and raw model reading as committed recordings. The user runs it once on the draft PR's branch and pushes them. The fixes are built and tested against the recordings on Linux and CI, and the user runs it once more at the end. Rejected: one run at the end with hand-written OCR text; two separate plans. |
| What about names and brands? | User: replace the real product names in the model's instructions (plan 55's examples) with a description of the pattern. HealthCore flags a name or brand that uses a word the photos' OCR text doesn't contain. Add one sentence saying the brand is the maker's name or logo, not a slogan or claim; keep it only if the final run shows brands improving with nothing else worse. Rejected: no brand sentence; leaving names and brands for later. |
| The fixtures' `expected.json` files are still `draft`. Who verifies them? | User: Claude checks every value against the committed photos (what the scan reads), lists each fixture's values and any correction in the PR, and sets `status` to `verified` once the user confirms there. Rejected: the user checking the physical packages first; leaving them as drafts. |
| Is backwards compatibility needed? | User (with the scope): no. Nothing stored changes shape: no schema or backup change. A pending scan's stored result gains new flag reasons; an older app version decodes an unknown reason as "The scan wasn't sure about this value" (the existing fallback in `PendingScanResult`), which is acceptable. |
| What is out of scope? | User (with the scope): scan speed (#118), checks against the % Daily Value column (offered and declined), using bundled barcode data for names, new fixtures, and recipe import. |
| What is the target? | User (with the scope): no field that is right in #175's report goes wrong, and the 6 wrong nutrient values come out right or flagged. |
| How are names scored? | Auto-resolved from plan 55 (archived): exactly, ignoring case, spacing and punctuation. "Dole cocktail Pineapple Passion Mango" stays a miss against "Dole Pineapple Passion Mango Cocktail"; the PR lists every name miss with what the scan said. |
| A model value with no clear OCR line to confirm it (a row whose name OCR clipped, or a row the model made up): when is it flagged? | User (refinement): the value is kept, and flagged only when OCR confirmed at least half of the model's other rows. A fixed rule, not tuned to the fixtures. Rejected: never flagging it (a wrong value on a row OCR couldn't read would slip through); always flagging it (a poorly read label would flag every row). |
| The final run measures two instruction changes at once. How are they told apart? | User (refinement): keep the code simple. The final run measures both. Only if brands aren't better, or another field is worse, the brand sentence is removed and the user runs the evaluation a third time. So: two runs, three at most. Rejected: scanning both variants in one run (the reader would need a test-only way to swap its instructions); dropping the brand sentence. |
| Which of the 3 scans is scored? | Auto-resolved (refinement, approved): all of them. #175's report scores only the first scan, and the Doritos OCR text and name differed between runs, so a first-scan score can change by chance. A field counts as right only when it's right in every run. The first run's recordings give the baseline for each run. |
| What does the replay test fail on? | Auto-resolved (refinement, approved): any wrong field outside a committed list of known misses, flagged or not. Failing only on unflagged misses wouldn't enforce "no field that's right goes wrong". |
| How are flags counted? | Auto-resolved (refinement, approved): by reason. A value the cross-check filled or replaced is flagged by design and is usually right, so it isn't counted as a false alarm. Flag precision is reported for the other reasons, and the corrected values are listed with whether each is right. |
| Where does the scoring shared by two packages' tests live? | Auto-resolved (refinement, approved) from `Packages/HealthCore/Package.swift`: test targets in different packages can't share code, so the expected values, the recording format and the scoring go in a small Foundation-only evaluation-support target in HealthCore's package, as `ReferenceFoodSources` is. HealthCore's and LabelScanning's tests use it. The app and the watch never link it. |
| How do UI tests show the new flags? | Auto-resolved (refinement, approved) from `LabelScanService`: the stubbed `StubPageReader` returns no OCR text, so the cross-check doesn't run in today's UI tests and they don't change. A new launch argument gives the stub sample OCR text for the tests that show the new flags. |
| What isn't cross-checked? | Auto-resolved (refinement, approved): a label with two amount columns (no row is clear, so the draft is built as today), and the basis and serving size (5 of 5 right in #175). Check Label shows the saved and scanned values side by side and no flags, so the new flags don't appear there; its scanned values come from the cross-checked draft. |
| Does a change to a recording run the replay test in CI? | Auto-resolved (refinement) from `.github/workflows/ci.yml`: yes. Only `.md` files and the listed docs paths skip the `linux` job; `recording.json` and `expected.json` don't. |
| First run (2026-12-23): OCR has a clear line as read for 3 of the 6 missed rows, 2 more with the first letter missing ("odium 170 mg", "alcium 50 mg") and 1 with it misread ("botassium 100 mg"). Does the stop rule apply, and what does the row reader accept? | User (first run): go on. A row name counts as a nutrient when it matches exactly one nutrient name of 6 or more letters once its first letter is added back or replaced. Rejected: a missing letter only (potassium would keep the model's wrong value, flagged as unconfirmed), and stopping. |
| First run (2026-12-23): the name and brand check with exact words would flag right values on Doritos (OCR read "Dorites" and Cyrillic "ПАСНО") and WowButter ("WOW SUTTER"). Which check is built? | User (first run): a tolerant match. A word is on the package when the OCR text has it, has it within one letter (words of 5 or more letters), has it split in two, has it joined with its neighbours ("OLDELPASO" for "Old El Paso"), or has it in lookalike letters (Cyrillic or Greek for Latin). Rejected: exact words (4 false flags on the recordings) and dropping the check. |
| First run (2026-12-23): are the fixtures' expected values confirmed? | User (first run): yes, for all five fixtures. `expected.json` is `verified`. |
| Second run (2026-12-23, new instructions): brands fell from 3/5 to 2/5, and WowButter's name and one Doritos basis went wrong (69/78 against 72/78, both with the cross-check). What happens to the instructions? | User (second run): the plan's rule. The brand sentence is removed, the examples stay out, and the user runs a third time. If names are still worse than the first run, the original instructions are restored with the first run's recordings, and no fourth run is needed. Rejected: restoring both at once, and keeping both. |
| Third run (2026-12-23, examples removed, original brand guide): names and brands were as bad as in the second run ("Wow Butter Simple", "Doritos, Cheesy", brand "Los Proces"), so the brand sentence wasn't the cause. What ships? | User (second run's answer, applied): the original instructions, with their examples, and the first run's recordings, which were made with those instructions. 72/78 fields right on every run. The name check flags an example word that leaks into another product's name. The remaining name and brand misses go to a new issue. |

## Executive Summary

The evaluation in #175 scored 67 of 78 fields right, and flagged none of the 11 wrong ones. Six of them are nutrient values: on the Doritos bag, cholesterol, sodium, potassium and calcium each took the next row's amount; Calories was missing on Just Soup; trans fat was missing on the Old El Paso kit. The other five are names and brands, including "Doritos Stand in Stuff Taco" for the Old El Paso kit, where the model copied the example in its own instructions.

Copying a number from a printed line is work OCR already does, so this plan adds a deterministic cross-check in HealthCore. It reads the nutrient rows from Vision's OCR text and compares them with the model's rows. A clear OCR line fills a missing value and overrides a disagreeing one, and the field is flagged so the user checks it. The same text grounds the name and brand: a word that isn't in the photos' text is flagged. The model's instructions lose their real product names and gain one sentence about what a brand is. Nothing is estimated, nothing is saved automatically, and the food form's review stays the last word.

Only the user's Mac can run the real model, so the plan makes each run count. The evaluation saves what OCR and the model returned for each fixture as committed recordings. A replay test then runs HealthCore's rules over those recordings on Linux and in CI, so the cross-check is built against real data and can't regress unnoticed. The user runs the evaluation twice: once to make the recordings, once to measure the result. A third run is needed only if the brand sentence has to come out.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The model's nutrient rows are trusted as given. A row shifted by one line, or left out, reaches the form unflagged. | Each row is compared with the OCR line for the same nutrient. A clear OCR amount fills a missing value or replaces a disagreeing one, flagged. | 6 wrong nutrient values in #175, none flagged. |
| Missing Calories isn't flagged. | A draft with no Calories after the cross-check is flagged "Not found on the label." | Just Soup had no energy and no flag. Nearly every label states Calories. |
| The instructions say "using only words printed on the package", and nothing checks it. | A name or brand word that the photos' OCR text doesn't contain is flagged. | "Doritos" on the Old El Paso kit. |
| The name guide and the instructions give "Doritos Nacho Cheese" and "Cheerios Honey Nut" as examples. | They describe the pattern (product line, then variety or flavour) without naming a real product. | The example leaked into a scan. A fixture is also Doritos, so the example flatters the score. |
| The brand guide says "Brand name". | One more sentence: the brand is the maker's name or logo, not a slogan or claim. Kept only if the final run supports it. | "Family Recipe" was read as Just Soup's brand. |
| The report gives each field's result, but not the OCR text or the model's raw rows. | Each run records both, and the report says for each wrong field where it was lost: OCR, the model, or HealthCore's normaliser. | A miss can't be traced today. |
| The report scores only the first of each fixture's 3 scans. | It scores every run, and a field counts as right only when it's right in all of them. | The Doritos OCR text and name differed between runs. |
| The evaluation reads OCR a second time to compare runs, because the scanner doesn't return its OCR text. | The scanner's report carries the OCR text and raw reading it used. | "OCR identical" should describe what the model was given. |
| HealthCore's label rules are tested only on hand-written rows. | A replay test runs them over the fixtures' recordings on Linux and in CI and scores them against `expected.json`. | Real OCR and model output, checked on every push, without Apple Intelligence. |
| All five `expected.json` files are `draft`. | Checked against the photos, confirmed by the user in the PR, and marked `verified`. | #175 asks for this first. Scores are only as good as these values. |

### Background

**The report's misses** (first scan of each fixture; values are scan / expected):

| Fixture | Field | Scan | Expected | Likely stage |
| --- | --- | --- | --- | --- |
| Doritos | cholesterol | 170 mg | 0 mg | Model: took sodium's amount |
| Doritos | sodium | 100 mg | 170 mg | Model: took potassium's amount |
| Doritos | potassium | 50 mg | 100 mg | Model: took calcium's amount |
| Doritos | calcium | 0 mg | 50 mg | Model |
| Just Soup | energy | none | 50 kcal | Unknown: model or normaliser |
| Old El Paso | trans fat | none | 0 g | Unknown: model or normaliser |
| Just Soup | name, brand | Family Recipe Broccoli & Cheese, Family Recipe | Just Soup Creamy Broccoli & Cheese, Just Soup | Model: a banner read as the brand |
| Old El Paso | name | Doritos Stand in Stuff Taco | Old El Paso Stand 'n Stuff Taco Dinner Kit | Model: instruction example copied |
| Old El Paso | brand | Oldelpaso | Old El Paso | OCR or model: the logo as one word |
| Dole | name | Dole cocktail Pineapple Passion Mango | Dole Pineapple Passion Mango Cocktail | Model: word order |

Also: the Doritos name differed between runs ("Doritos Nacho Cheese", then "Doritos Tortilla Chips" twice), and its OCR text differed between runs. The other four fixtures gave identical OCR and drafts. "Likely stage" is a reading of the photos, not a measurement; the first run's recordings replace it.

**In the photos**, all six nutrient rows are printed clearly ("Cholesterol / Cholestérol 0 mg", "Sodium 170 mg", "Calories 50", "+ Trans / trans 0 g"). The Doritos bag curves, so the first letters of some row names ("Sodium", "Potassium", "Calcium", "Iron") sit at the photo's edge; OCR may have clipped them. The Doritos, Just Soup and Old El Paso `expected.json` values match their panel photos.

**The pipeline** (README "Label scanning"): Vision OCR (`DocumentReader`, giving a transcript, lines largest first, and table rows) → the model (`FoundationModelLabelReader`, a `GeneratedLabel` with nutrient rows as printed) → HealthCore (`LabelNormalizer`, then `LabelChecker`'s flags) → the food form's "values to check" review. `LabelDraftBuilder.build(from:)` gets the model's reading only; the OCR text stops at the model's prompt.

**Existing pieces the cross-check reuses**: `NutrientNameMatcher` (English and French row names), `LabelNumber` and `LabelUnit` (amounts and units as printed), `LabelNormalizer` (kJ to kcal, salt to sodium), `LabelFlag` and its messages, and `FoodForm`'s flag rows.

**Constraints**:
- Vision OCR and Apple Intelligence don't work on CI or the Mac VMs (CLAUDE.md). Only the user's Mac runs the evaluation (`LABEL_SCANNING_EVALUATION=1`), about 5 minutes a run.
- Scans are greedy since plan 37, so the same photos and model give the same draft; a macOS update can change the model. The report names the macOS version.
- "Never auto-save AI output. A scan only pre-fills the food form" (CLAUDE.md). The cross-check changes what is pre-filled, never what is saved.
- No network in the scanning pipeline. Label rules live in HealthCore and are tested on Linux.
- The model's `uncertainFields` flagged nothing in 15 scans. It stays, but the plan doesn't rely on it.

## Architectural Approach

```mermaid
flowchart LR
    P[Photos] --> O[Vision OCR]
    O --> M[Model: name, brand, basis, rows]
    O -->|OCR text, new| X
    M --> N[LabelNormalizer]
    N --> X[OCR cross-check, new: nutrient rows, name and brand words]
    X --> C[LabelChecker flags]
    C --> F[Food form: values to check]
    O -.-> R[(recording.json per fixture)]
    M -.-> R
    R -.-> T[Replay test: Linux and CI]
    T -.-> X
```

### Recordings and Attribution (LabelScanning, the evaluation)

**Objective**: make every miss traceable, and give HealthCore real data to be tested on.

- `LabelScanner`'s report carries what the scan used: the front and panel OCR text and the model's raw reading. The evaluation stops reading OCR a second time, so its "OCR identical" line describes what the model was given.
- For each fixture the evaluation writes `LabelScanningEvaluation/Fixtures/<product>/recording.json`: for each of the 3 runs, the OCR text (transcript, lines, table rows) and the model's raw reading and strategy, with the macOS version and scan language. Recordings are committed. They're generated files: never edited by hand, and refreshed by any later run.
- The report scores every run, not just the first, and its summary counts a field as right only when it's right in every run.
- The report gains, for each wrong field, the OCR line for it (or "none"), the model's row for it (or "none"), and where the value was lost: OCR, the model, or the normaliser. When OCR text differs between runs, it shows the lines that differ.
- Flags are counted by reason. Values the cross-check filled or replaced are listed with whether each is right, apart from flag precision, which covers the other reasons.
- The expected values, the recording format and the scoring move to a small Foundation-only evaluation-support target in HealthCore's package, so the replay test (below) and the evaluation share one copy. Only test targets depend on it.
- The fixture tests that already run on CI also check that a `recording.json`, when present, is well formed.
- The OCR text needs a Foundation-only value type in HealthCore (the cross-check and the replay test read it on Linux). LabelScanning maps `RecognizedPage` to it.

### The First Run Decides

**Objective**: build the fixes on what OCR and the model actually returned.

The user runs the evaluation once on the branch, with only the recording changes in, and pushes the five recordings (or attaches them to the PR for the implementer to commit). They are also the baseline: each field's result in each of the 3 runs, before any fix. Before any cross-check code, the implementer writes on the PR what the recordings show for each miss, and any difference from #175's report. Three points in this plan are assumptions until then, each with a stop rule:

- **OCR states the missed rows.** If the OCR text has a clear line for fewer than 4 of the 6 nutrient misses, the cross-check can't meet the target. Stop and ask the user before going on.
- **A clipped row name.** If OCR dropped a name's first letter ("odium 170 mg"), the row matches no nutrient. A narrow rule (a name missing only its first letter, long enough to match one nutrient only) is added only if the recordings show this.
- **Doritos' OCR differing between runs.** If the difference comes from the app's own code (the order of the front's lines, or the cut to 10 lines), make it deterministic. If Vision itself returns different text for the same image, record that on #175 and change nothing.

### OCR Cross-Check of Nutrient Rows (HealthCore)

**Objective**: get printed numbers right without trusting the model to copy them.

HealthCore reads nutrient rows from the OCR text (the lines of the table's cells when Vision found a table, otherwise the recognised lines; the first run found a table on one panel of five, and the transcript joins some lines) with the same name, number and unit rules as the normaliser. An OCR row counts only when it's clear: one nutrient name directly followed by one amount, in a unit that fits the nutrient (or none, for Calories). Percentages are ignored. A line naming two nutrients counts only when each name is directly followed by its own amount. Two lines that disagree about one nutrient count for nothing. A row name with a damaged first letter ("odium", "botassium") counts when it matches exactly one nutrient name of 6 or more letters once the letter is added back or replaced (Plan Clarifications, first run).

The draft is then built from both readings:

| OCR row | Model's value | Draft value | Flag |
| --- | --- | --- | --- |
| Clear | The same, once both are normalised | That value | None |
| Clear | Different | OCR's | Yes: the message gives both values |
| Clear | None | OCR's | Yes: read from the label's text |
| None | Present | The model's | Only when OCR confirmed at least half of the model's other rows |
| None | None | Missing | Calories: "Not found on the label." Other nutrients: none |

- OCR rows go through the normaliser's existing rules (kcal over kJ, salt to sodium, canonical units), so there's one set of conversions.
- `LabelDraftBuilder` takes the OCR text as an optional input. Without it (UI test seeds, a scan with no OCR text) the draft is built as it is today.
- All three reading strategies get the cross-check, and so does a barcode's Check Label, which uses the same scanner. `LabelCorrection`'s comparison doesn't change. Check Label shows the saved and scanned values side by side, not flags, so an override there shows as a difference from the saved food.
- Not cross-checked: a label with two amount columns (a name followed by two amounts isn't a clear row, so every value is the model's, as today), and the basis and serving size.
- New flag reasons get messages that follow `docs/ui-text.md`, with energy in the user's unit as `LabelFlag.message(energyUnit:locale:)` does now. `PendingScanResult` encodes and decodes them.
- Flags still never block saving, and the checker's other checks (energy against 4/4/9, parts above their parent, impossible amounts) run on the final values.

### Name and Brand Grounding (HealthCore)

**Objective**: catch a name or brand the model made up.

Each word of the name and of the brand is looked for in the OCR text of both photos, ignoring case, accents and punctuation. The match is tolerant, because OCR misreads large type (Plan Clarifications, first run): a word is there when the text has it, has it within one letter (words of 5 or more letters), has it split in two ("WOW SUTTER"), has it joined with its neighbours ("OLDELPASO"), or has it in lookalike letters. A field with a word that isn't there is flagged, and the message names the word. The check never changes the name or brand. It's skipped when there's no OCR text to check against. It can't catch a wrong choice among printed words ("Family Recipe"); the instructions cover that.

### Model Instructions (LabelScanning)

**Objective**: stop the instructions leaking into the answer, and say what a brand is.

- The `name` guide and `instructions(for:)` describe the everyday name (the product line people say first, then the variety or flavour, never only a flavour, only words printed on the package) without naming a real product. Plan 55's rules stay; only its examples go.
- The `brand` guide gains one sentence: the brand is the maker's name or logo, not a slogan or claim printed on the package. No example names a real product.
- These changes can't be tested on CI. The final run measures both against the first run. If brands aren't better, or any other field is worse, the brand sentence is removed and the user runs the evaluation a third time to confirm (Plan Clarifications).
- **Outcome (2026-12-23):** neither change shipped. Names and brands were worse without the examples in the second and third runs, with and without the brand sentence, so the instructions and guides are back to their text before this plan (Plan Clarifications, second and third run). A LabelScanning test pins the examples, and the name check flags an example word that leaks into another product's name.

### Replay Test (HealthCore tests)

**Objective**: keep the measured accuracy from regressing, on Linux.

A HealthCore test loads each fixture's `recording.json` and `expected.json`, builds a draft from each run's recorded reading and OCR text, and scores it with the evaluation's rules (text exactly, ignoring case and punctuation; numbers within the larger of 0.5 and 5 %; energy within 5 kcal). It fails when any field outside a short, committed list of known misses is wrong, flagged or not; the list says for each miss whether it's flagged. The scoring comes from the evaluation-support target, so it exists once. A changed recording or `expected.json` already runs CI's `linux` job (Plan Clarifications).

### Expected Values (fixtures)

**Objective**: scores the user can trust.

Check every `expected.json` value against that fixture's front and panel photos. List each fixture's values, and any correction, in the PR. Set `status` to `verified` once the user confirms there; until then they stay `draft`.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **OCR didn't read the rows the model got wrong**: then the cross-check has nothing to compare.
    - **Mitigation**: the first run's recordings show this before any cross-check code is written, with a stop rule (The First Run Decides).
- **OCR misreads a number the model read correctly from the photo**: the OCR value wins and the draft gets worse.
    - **Mitigation**: only clear rows count, and every override is flagged with both values, so the user sees the model's reading too. The replay test and the final run report any field that went from right to wrong; the target allows none.
- **Too many flags**: a filled or unconfirmed value is flagged even when it's right, so "values to check" grows.
    - **Mitigation**: agreement is never flagged, and the unconfirmed flag applies only when OCR confirmed at least half of the model's other rows. The final report counts flags by reason and lists the right values each reason flagged. The PR shows that list, and the user decides there whether any reason is too noisy to merge.
- **The instruction changes make names worse**: without examples a small model may follow the pattern less well.
    - **Mitigation**: the final run compares names with the first run. If names get worse, the PR says so and the user decides whether the examples come back in another form.
- **A macOS update changes the model between the two runs.**
    - **Mitigation**: both reports name the macOS version. If it changed, run the evaluation on `main` again for a fair baseline.
</details>

<details>
<summary>Implementation Risks</summary>

- **The plan waits on the user two or three times**: the first run (recordings), the final run, and a third only if the brand sentence is removed.
    - **Mitigation**: the PR stays a draft and says what it's waiting for. Work that doesn't need the recordings (the scanner's report, the report's attribution, the expected values check) is done before asking for the first run. The instruction changes wait until after it, because the first run is the baseline for today's instructions.
- **Five fixtures is a small sample**: rules can be fitted to them.
    - **Mitigation**: the cross-check uses general label rules (name, amount, unit), not fixture-specific ones, and has its own unit tests on hand-written rows for cases the fixtures lack (per 100 g, kJ and kcal, decimal commas, salt). New fixtures are out of scope.
- **The evaluation-support target ends up in the app**: it's test support, not app code.
    - **Mitigation**: it has no resources and only test targets depend on it, as with `ReferenceFoodSources`; `project.yml` doesn't name it.
- **Open PR #389 and plan 73 change `FoodForm` and the scan UI tests.**
    - **Mitigation**: this plan only adds flag messages there. Whichever lands second rebases.
</details>

## Success Criteria

### Primary Success Criteria

1. On the final run, no field that was right in every run of the first run's recordings is wrong in any run, and each of the six wrong nutrient values is right or flagged in every run. Rows whose OCR line is clear are right.
2. The final report shows flag recall above 0 of 11, counts flags by reason, and the Old El Paso name either has no "Doritos" or is flagged.
3. The replay test passes on Linux and in CI against the committed recordings with only the listed known misses, and `swift test` passes in `Packages/HealthCore`.
4. The report traces every remaining wrong field to OCR, the model or the normaliser.
5. All five `expected.json` files are `verified`, with the user's confirmation in the PR.
6. The PR has screenshots of the food form's review showing the new flags, on iOS and macOS, and meets the Demo Readiness checklist in `POST_EXECUTION.md`.
7. CI passes with no build warnings.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` on Linux. Confirm the new cross-check and grounding tests pass, and print the replay test's score for each fixture and run: fields right, wrong and flagged, wrong and unflagged, and flags by reason.
2. Compare that score with the first run's recordings (and #175's report) field by field, and list any field that changed in either direction in the PR.
3. Run `scripts/mac-vm/run.sh packages`, then `build`, then `ios --changed` and `macos --changed`. Exit status 75 means no VM ran: mark the PR ready and let CI test it.
4. Ask the user to run `LABEL_SCANNING_EVALUATION=1 swift test --package-path Packages/LabelScanning --filter Evaluation` on the branch twice: once for the first recordings, once at the end, and a third time only if the brand sentence is removed. Put every run's `latest-report.md` in the PR and check Success Criteria 1, 2 and 4 against the final one. Until the final run, the PR says the accuracy is **unverified**.
5. UI evidence: a new launch argument gives the stubbed scanner sample OCR text that disagrees with one of its rows, states one row it lacks, and lacks one word of its name, so the review shows a value replaced from the label's text, a value filled from it, and a name to check. Without the argument the stub returns no OCR text, as now, so other UI tests don't change. `ScanFlowTests` asserts both flags (a gate test) and an evidence test (`testEvidence…`, one launch, `setAppearance(_:in:)`) captures the review in light and dark, plus larger text on iOS. Download CI's `ui-media` artifact, look at each screenshot (the flag messages read as sentences, with real values and the user's energy unit), and embed them in the PR for iOS and macOS as "Pull Request UI Evidence" describes. Sample data: the stub's Dole Pineapple Passion Mango Cocktail reading. States to show: a value replaced from the label's text, a value filled from it, a name word not found, and a scan with no new flags. If the PR changes the screen without changing its test class, add the `ui-evidence` label.
6. Read the PR's list of `expected.json` values against the photos once more before asking the user to confirm them.

## Documentation

Does this plan need to update the documentation or AGENTS.md? Yes.

- `README.md`, "Label scanning": step 3 says HealthCore also compares the model's rows with the OCR text, uses a clear OCR amount for a missing or different value, and flags it; step 4's flags include a name or brand word not found on the package.
- `LabelScanningEvaluation/Fixtures/README.md`: `recording.json` (what it holds, that the evaluation writes it, that it's committed and never edited by hand), the attribution in the report, the replay test, the fixtures' `verified` status, and the measured accuracy in place of "scanning accuracy is **not measured**".
- `CLAUDE.md` (the project's AGENTS.md), the label scanning lines: the OCR cross-check lives in HealthCore; the model's instructions never name a real product; recordings are generated by the evaluation; the evaluation-support target is linked only by tests.
- `docs/ui-text.md`: only if a new flag message adds a term to the glossary.

## Resource Requirements

### Development Skills

Swift, HealthCore's label rules, Vision's document recognition output, Foundation Models guided generation, XCUITest.

### Technical Infrastructure

Swift on Linux for HealthCore; the Mac VMs and CI for the Apple packages and UI tests; the user's Apple Intelligence Mac for the two evaluation runs. No new dependencies and no new data sources.

## Integration Strategy

- One implementation PR, opened as a draft, with `Closes: #175`. Anything still wrong after the final run is listed in the PR and filed as a new issue.
- The cross-check is additive: with no OCR text, a draft is built exactly as today. No schema, backup or HealthStore change.
- The recordings live beside the fixtures and are read only by tests.

## Notes

### Out of Scope

Scan speed (#118), checks against the % Daily Value column, using bundled barcode data for a scanned food's name or brand (plan 58 decided those values are never merged into a label scan), new fixtures, recipe import, Private Cloud Compute tuning, and the model's `uncertainFields`.

### Change Log

- 2026-12-22: Created from #175's report, interactively. The user chose the OCR cross-check with OCR's value winning and flagged, two evaluation runs in one plan, the name and brand changes, and verification of the expected values against the photos, and approved the scope with no backwards-compatibility work.
- 2026-12-22: Refined interactively. The user set the unconfirmed-value flag rule (at least half of the model's other rows confirmed by OCR) and the third-run rule for the brand sentence. Approved fixes: every run is scored, the replay test fails on any wrong field outside the known misses, flags are counted by reason, shared scoring lives in an evaluation-support target, UI evidence uses sample OCR text behind a launch argument, the stop rule is exact (fewer than 4 of 6), and the limits (two-column labels, serving size, Check Label) are stated.
- 2026-12-22: Tasks generated (12, in 10 phases). Corrected one sentence under Implementation Risks: the instruction changes are made after the first run, not before it, so that run measures today's instructions.
- 2026-12-23: First run reviewed (PR #395). The misses match #175. Vision found a table on one panel of five, so the row reader uses recognised lines. The user chose the damaged-first-letter rule and the tolerant name and brand match, and confirmed the fixtures' expected values. Doritos' OCR difference between runs is Vision's (one line read "Dorites" or "Doritos"); no app code changed.
- 2026-12-23: Second run reviewed (PR #395). Nutrients all right; names and brands worse than the first run. The user chose the plan's rule: the brand sentence was removed for a third run.
- 2026-12-23: Third run reviewed (PR #395). Names were still worse without the examples, so the model's instructions are back to their text before the plan, and the recordings are the first run's. The plan's instruction changes did not ship; the "Model Instructions" section describes what was tried.
- 2026-12-23: After an independent review of the diff, the row reader got stricter, each with tests: a kilojoule-only row never replaces Calories (it confirms within 1 kcal, or fills a missing value); a bare number before another amount gives no energy row ("1 046 kJ"); only a nutrient's own words may come before its amount ("Soluble Fiber" and "Other Carbohydrate" are no longer read as fibre and carbohydrate); a lone amount in the same table cell counts as a second column. The replay test now fails when the text adds a value `expected.json` doesn't list.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

```mermaid
graph TD
    001[Task 1: Evaluation support target] --> 002[Task 2: Scan report, recordings, attribution]
    002 --> 004[Task 4: First run review, needs the user's run]
    003[Task 3: Check expected values] --> 004
    004 --> 005[Task 5: OCR nutrient rows]
    005 --> 006[Task 6: Cross-check and flags]
    006 --> 007[Task 7: Name and brand grounding]
    007 --> 008[Task 8: Replay test]
    007 --> 009[Task 9: Scanner wiring and instructions]
    009 --> 010[Task 10: UI evidence for the new flags]
    008 --> 011[Task 11: Docs]
    010 --> 011
    011 --> 012[Task 12: Final run and results, needs the user's run]
```

### ✅ Phase 1: Evaluation Support and Expected Values
**Parallel Tasks:**
- ✔️ Task 1: Evaluation support target in HealthCore
- ✔️ Task 3: Check the fixtures' expected values against the photos (no corrections)

### ✅ Phase 2: Recordings in the Evaluation
**Parallel Tasks:**
- ✔️ Task 2: Scan report, recordings and attribution in the evaluation (depends on: 1)

### ✅ Phase 3: First Run
**Parallel Tasks:**
- ✔️ Task 4: First run: recordings and what they show (depends on: 2, 3; needs the user's evaluation run on their Apple Intelligence Mac)

### ✅ Phase 4: OCR Rows
**Parallel Tasks:**
- ✔️ Task 5: Read clear nutrient rows from OCR text (depends on: 4)

### ✅ Phase 5: Cross-Check
**Parallel Tasks:**
- ✔️ Task 6: Cross-check the model's nutrient rows against OCR, with flags (depends on: 5)

### ✅ Phase 6: Grounding
**Parallel Tasks:**
- ✔️ Task 7: Flag name and brand words that aren't on the package (depends on: 6)

### ✅ Phase 7: Replay and Scanner
**Parallel Tasks:**
- ✔️ Task 8: Replay the recordings through HealthCore on Linux (depends on: 7)
- ✔️ Task 9: Cross-checked drafts and new instructions in the scanner (depends on: 7)

### ✅ Phase 8: UI Evidence
**Parallel Tasks:**
- ✔️ Task 10: Show the new flags in the food form's review, with UI tests (depends on: 9)

### ✅ Phase 9: Documentation
**Parallel Tasks:**
- ✔️ Task 11: Documentation for the cross-check and the recordings (depends on: 8, 10)

### ✅ Phase 10: Final Run
**Parallel Tasks:**
- ✔️ Task 12: Final run: measure, decide the brand sentence, and report (depends on: 11; needs the user's evaluation run, and their confirmations in the PR)

### Post-phase Actions

- After Phase 2: run `scripts/mac-vm/run.sh packages` and `build`, push, and ask the user for the first evaluation run.
- After Phase 3: stop if Task 4's stop rule applies (OCR has a clear line for fewer than 4 of the 6 missed rows).
- After Phase 9: ask the user for the final evaluation run.

### Execution Summary
- Total Phases: 10
- Total Tasks: 12

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-23

### Results
- A scan's nutrient values are checked against the rows the panel's OCR text states clearly, and its name and brand words against the photos' text (HealthCore, `LabelDraftBuilder.build(from:front:panel:)`). Corrections and doubts are flagged in the food form's review.
- The evaluation writes each run to `recording.json`, attributes each miss to OCR, the model or the normaliser, and a HealthCore test replays the recordings on Linux.
- Measured on 2026-12-23 (macOS 27.3.1, 5 products, 3 scans each): 72 of 78 fields right on every scan, against 66 of 78 for the model alone. Every nutrient value is right; all 18 corrections are flagged. All six nutrient misses from #175 are fixed.
- The model's instructions are unchanged. The plan's two instruction changes were measured in the second and third runs, made names and brands worse, and were reverted with the user's agreement.
- Success Criteria: 1, 3, 4 and 5 met. 2 met from the replay's output (flags on wrong values 3 of 16, by reason; the Old El Paso name is flagged), not from `latest-report.md`, which was never posted. 6 and 7 are checked by CI once the PR is ready; the screenshots were captured and viewed on a Mac VM.

### Noteworthy Events
- Three evaluation runs were needed, as the plan allowed. Second run (no name examples, brand sentence): 69/78. Third run (no name examples): 70/78. Both had "Wow Butter Simple" for WowButter Creamy and lower-case names; the first run's instructions and recordings ship.
- Vision's OCR of the Doritos front varied between scans of the same photo ("Dorites" and "Doritos"), which changed the model's name for it. Noted on #175.
- `latest-report.md` was not posted for any run, so timings were not compared.
- Code review gate, verbatim: `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: this sign-in ends between 2026-12-29 and 2027-01-01 (in 5 days at the earliest). Renewing it does not move those dates. Run claude auth login before then, or use claude setup-token for unattended jobs.\nWarning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. The shell write was blocked because Claude Code needs your approval before a command can create files in this workspace. I didn't try another way around that, and nothing was written.\n\nThis is the command I ran:\n\n```bash\nprintf 'strikethroo-readiness:0aff494b-d918-4bd3-a030-e282e1ae247f\\n' > strikethroo-readiness.txt\n```\n\nTo finish this, you can do one of the following:\n- **Approve it:** tell me to retry, then accept the permission prompt.\n- **Change the permissions:** if this is an automated check with nobody to answer prompts, start the session in a permission mode that allows shell writes in the workspace.\n- **Run it yourself:** enter the command above from `/tmp/strikethroo-harness-probe-ng4TBy`. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: this sign-in ends between 2026-12-29 and 2027-01-01 (in 5 days at the earliest). Renewing it does not move those dates. Run claude auth login before then, or use claude setup-token for unattended jobs. Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. The shell write was blocked because Claude Code needs your approval before a command can create files in this workspace. I didn't try another way around that, and nothing was written. This is the command I ran: ```bash printf 'strikethroo-readiness:0aff494b-d918-4bd3-a030-e282e1ae247f\\n' > strikethroo-readiness.txt ``` To finish this, you can do one of the following: - **Approve it:** tell me to retry, then accept the permission prompt. - **Change the permissions:** if this is an automated check with nobody to answer prompts, start the session in a permission mode that allows shell writes in the workspace. - **Run it yourself:** enter the command above from `/tmp/strikethroo-harness-probe-ng4TBy`. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}`
- The gate ran once and was not re-run. Its reviewer session could not write its readiness file (a permission prompt with nobody to answer it), and no other harness is installed. The reviewer was pinned to Opus with `ANTHROPIC_MODEL=opus`.
- In its place, one independent Opus subagent reviewed the diff (uncertified). It reported 3 major and 2 minor findings. Acted on, each reproduced with a failing test first: space-grouped kilojoules read as 1 or 11 Calories; a kilojoule-only row replacing printed Calories; a row under a nutrient ("Soluble Fiber", "Other Carbohydrate") taken as the nutrient; a lone amount in the same table cell not counted as a second column; the replay test passing when the text adds a value `expected.json` doesn't list. Not acted on: without a table, one stray second-column amount doesn't stop the check (two or more do), because one amount alone on a line is common in single-column OCR; a replaced value is always flagged with both values. Also not acted on: a fixture without `recording.json` is skipped by the replay, as designed for fixtures not yet run.
- After the fixes, the gates were re-run: HealthCore on Linux (600 tests), the four packages and both builds on a Mac VM (no warnings), and the `--changed` UI selections (iPhone 20 tests, macOS 26 tests, 0 failures).

### Necessary follow-ups
- #411: the six name and brand fields still wrong, with what was tried and ideas that each need an evaluation run.
- Two right values are flagged as not confirmed on every scan (Dole's Calories, Just Soup's sugars) because OCR misread their rows. Watch whether that is noise in daily use.
- Two-column labels have no fixture; their handling is covered by hand-written tests only.
- The review gate needs a reviewer session that may write its readiness file, or another harness, before it can certify a review in this environment.

