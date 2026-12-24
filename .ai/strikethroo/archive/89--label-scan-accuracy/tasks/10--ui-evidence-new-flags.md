---
id: 10
group: "app-ui"
dependencies: [9]
status: "completed"
created: 2026-12-22
skills:
  - swiftui
  - xcuitest
complexity_score: 4
execution_profile: "standard-implementation"
---
# Show the new flags in the food form's review, with UI tests

## Objective
Prove in the app that a scan's review shows the new flags: a value replaced from the label's text, a value filled from it, and a name word not found, on iOS and macOS, with screenshots for the PR.

## Skills Required
swiftui (the app's stubbed scanner), xcuitest (a gate test and an evidence test).

## Acceptance Criteria
- [ ] A new launch argument makes the stubbed scanner's `StubPageReader` return sample OCR text. Without it the stub returns an empty page, as now, and every existing UI test passes unchanged.
- [ ] With the argument, the stub's Dole reading opens a review whose "values to check" lists Name (a word not in the text), Brand (the stub's existing uncertain brand), Fat (replaced: the text says 0 g, the reading 5 g) and Potassium (filled from the text), and no energy mismatch.
- [ ] A gate test in `ScanFlowTests` asserts those four rows (`values-to-check-<key>`), each field's flag (`flag-<key>`), and that Fat shows the text's value.
- [ ] An evidence test named `testEvidence…` launches once, captures the review in light and dark with `setAppearance(_:in:)`, and on iOS a second launch captures it with a larger text size (`-UIPreferredContentSizeCategoryName`).
- [ ] The flag messages in the screenshots read as sentences, with real amounts and units and energy in the user's unit; nothing is truncated badly at the larger text size. Look at each screenshot before reporting.
- [ ] No change to `FoodForm` is needed for the messages to show; if one is, say why.
- [ ] `scripts/mac-vm/run.sh build`, then `scripts/mac-vm/run.sh ios --changed` and `scripts/mac-vm/run.sh macos --changed` pass (exit status 75: no VM ran; say so and leave it to CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`HealthTracker/Scanning/LabelScanService.swift` (`StubPageReader`, `StubLabelReader`, the stub launch arguments), `HealthTrackerUITests/ScanFlowTests.swift`, `HealthTracker/Foods/FoodForm.swift` (read only, unless needed). App and UI test code can't be built on Linux: verify on a Mac VM or CI and say which.

## Input Dependencies
Task 9: the scanner passes OCR text to the draft builder. Tasks 6 and 7: the flag reasons and messages.

## Output Artifacts
The launch argument, the two UI tests, and the screenshots task 12 embeds in the PR.

## Implementation Notes
<details>

- `StubPageReader` (bottom of `LabelScanService.swift`) reads both photos with the same function and can't tell the front from the panel, so return one page that has both: front lines "Dole" and "Pineapple Mango Cocktail" (no "Passion", so the stub's name "Pineapple Passion Mango Cocktail" is flagged), and table rows "Calories 150", "Fat / Lipides 0 g", "Carbohydrate / Glucides 35 g", "Sugars / Sucres 33 g", "Protein / Protéines 0.3 g", "Sodium 10 mg", "Potassium 75 mg". These are the real Dole fixture's values (`LabelScanningEvaluation/Fixtures/dole-pineapple-passion-mango-cocktail/expected.json`).
- Why these flags: the stub reading has Fat 5 g (replaced by 0 g, so its 4/4/9 energy mismatch goes away), no Potassium (filled), and `uncertainFields: ["brand"]`.
- Name the argument like its neighbours (`-stub-label-scanner`, `-stub-label-read-delay`, `-stub-photo-barcode`), for example `-stub-label-ocr-text YES`, and document it in the comment on the stub. It only has an effect together with `-stub-label-scanner YES`.
- Follow `testStubbedScanPrefillsAFlaggedFoodThatSaves` for the flow (Foods, Scan Food, the photo step's sample, the queued scan, the review) and `testEvidenceBackgroundReadingLightAndDark` for the evidence pattern. An evidence test only takes screenshots and asserts nothing a gate test doesn't (README "UI test selection"); never relaunch only to change the colour scheme.
- Identifiers: `values-to-check` (the section header), `values-to-check-<field key>` (a row), `flag-<field key>` (a field's flag), from `FoodForm.swift`. Field keys are `LabelField.key`: "name", "brand", "totalFat", "potassium".
- `ScanFlowTests` is already selected for changes under `HealthTracker/Scanning/` and `Packages/LabelScanning/` (`.github/scripts/ui-test-selection.sh`). No map change is needed.
- Demo Readiness (`.ai/strikethroo/config/hooks/POST_EXECUTION.md`): realistic data, every state shown, VoiceOver labels (the flag rows already have "Check this value: …"), nothing relying on colour alone.
- Copy the screenshots out of the `.xcresult` only if running on a VM; CI uploads them as the `ui-media` artifact, which task 12 embeds.

</details>
