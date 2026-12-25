---
id: 9
group: "label-scanning"
dependencies: [7]
status: "completed"
created: 2026-12-22
skills:
  - swift
  - prompt-writing
complexity_score: 4
execution_profile: "standard-implementation"
---
# Cross-checked drafts and new instructions in the scanner

## Objective
`LabelScanner` gives the draft builder the OCR text it read, so every scan gets the cross-check and the grounding flags; and the model's instructions stop naming real products and say what a brand is.

## Skills Required
swift (the LabelScanning package), prompt-writing (Foundation Models instructions and `@Guide` descriptions).

## Acceptance Criteria
- [ ] `LabelScanner.scan(prepared:)` calls `LabelDraftBuilder.build` with the reading and the front and panel OCR text, for every reading strategy and model tier.
- [ ] A stubbed `LabelScannerTests` test shows a scan whose OCR text disagrees with the model's row giving the OCR value, flagged; and a name word missing from the OCR text is flagged. Existing stubbed tests pass, with their stubs or expectations updated where the new flags apply.
- [ ] The `name` `@Guide` description and `instructions(for:)` in `FoundationModelLabelReader.swift` name no real product or brand: `grep -n "Doritos\|Cheerios" Packages/LabelScanning/Sources` prints nothing. Plan 55's rules stay in words: the product line people say first, then the variety or flavour, never only a flavour, only words printed on the package, the brand repeated when it is the product line, never a manufacturer printed apart from it, in the app's language.
- [ ] The `brand` `@Guide` description gains one sentence: the brand is the maker's name or logo, not a slogan or claim printed on the package. No real product is named.
- [ ] The tests that pin the instruction text (`LabelScannerTests.swift` near line 172) are updated, and one asserts that neither the instructions nor the guides contain the fixtures' brand names.
- [ ] `scripts/mac-vm/run.sh packages` passes, then `scripts/mac-vm/run.sh build` (exit status 75: no VM ran, say so). The instruction changes are **unverified** until task 12's run: say so in the report.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/LabelScanning/Sources/LabelScanning/LabelScanner.swift` and `FoundationModelLabelReader.swift`, their tests. Apple-only: verify on a Mac VM or CI.

## Input Dependencies
Tasks 6 and 7: `LabelDraftBuilder` taking OCR text. Task 4 must be done first, because the first run measures the instructions as they are today.

## Output Artifacts
A scanner whose drafts are cross-checked (the app gets this with no app change), and the new instructions that task 12 measures.

## Implementation Notes
<details>

- Wiring: in `LabelScanner.scan(prepared:)`, `ready.input.frontText` and `ready.input.panelText` are the OCR pages; the call is `LabelDraftBuilder.build(from: reading.scanned)` today. Nothing else in the app builds a scan's draft, so Scan Food, background reads, Rescan and a barcode's Check Label all get the cross-check.
- `LabelScannerTests.StubPages` returns `RecognizedPage(transcript: "Nutrition Facts", tableRows: [["Calories 150"]])` for both photos. With the grounding check, the canned name ("Pineapple Passion Mango Cocktail") and brand ("Dole") are not in that text, so they would be flagged. Decide test by test: give the stub front text that contains those words where a test is about something else, and keep an explicit test for the flags. `PreparedLabelScanTests` and `ScanFailureTests` may need the same.
- Instructions: the two places are the `name` `@Guide` on `GeneratedLabel` and the sentence in `instructions(for:)` that begins "Give the product name in". Both contain "Doritos Nacho Cheese" today (the guide also "Cheerios Honey Nut"). Replace the examples with a description of the pattern; don't swap in other real or invented product names, because any example can leak into an answer (#175: "Doritos Stand in Stuff Taco" for an Old El Paso kit).
- Keep the instructions short: they share the model's small context window with the photos (`PromptBudget`).
- The brand sentence goes on the `brand` guide only, so it can be removed alone if task 12's run doesn't support it.
- The app's README and the fixtures README mention "Doritos Nacho Cheese" as an example for people. Leave those; only the model's text changes.
- This can't be checked against the real model here. Do not claim an accuracy change.
- Test philosophy ("write a few tests, mostly integration"). Write tests for: custom business logic and algorithms; critical user workflows and data transformations; edge cases and error conditions in core functionality; integration points between components; complex validation or calculation logic. Do not write tests for: third-party library and framework functionality; simple CRUD without custom logic; trivial getters/setters and static configuration; obvious functionality that would break immediately if incorrect. Combine related scenarios into one test where it reads well.

</details>
