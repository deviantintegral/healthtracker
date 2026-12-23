---
id: 6
group: "healthcore-cross-check"
dependencies: [5]
status: "completed"
created: 2026-12-22
skills:
  - swift
  - swift-testing
complexity_score: 6
complexity_notes: "One skill, but several rules and a stored format. Kept as one task because the reconciliation table, its flag reasons and their coding change the same three files and can't be tested apart."
execution_profile: "standard-implementation"
---
# Cross-check the model's nutrient rows against OCR, with flags

## Objective
`LabelDraftBuilder` builds a draft from the model's reading and the OCR text: a clear OCR amount fills a missing value or replaces a different one, flagged; an unconfirmed value is flagged when OCR read the table; missing Calories is flagged.

## Skills Required
swift (HealthCore's label rules, Codable), swift-testing.

## Acceptance Criteria
- [ ] `LabelDraftBuilder.build` takes the model's `ScannedLabel` and, optionally, the front and panel `RecognizedPage`. Without OCR text, or with an empty panel page, the draft is exactly what it is today (existing `LabelCheckTests` pass unchanged).
- [ ] Each nutrient follows this table, comparing values after both readings are normalised:

  | OCR row | Model's value | Draft value | Flag |
  | --- | --- | --- | --- |
  | Clear | The same | That value | None |
  | Clear | Different | OCR's | Replaced: the message gives both values |
  | Clear | None | OCR's | Filled: read from the label's text |
  | None | Present | The model's | Unconfirmed, only when OCR confirmed at least half of the model's other nutrient values |
  | None | None | Missing | Calories: the existing "Not found on the label." Other nutrients: none |

- [ ] The basis, serving sizes, name and brand are not changed by this task.
- [ ] Two columns without a table (a gap task 5 reported): when a page has no table rows and two or more recognised lines hold only an amount in a mass or energy unit ("12 g" on its own line), `OCRNutrientRows` returns no rows, so such a label is not cross-checked. Percent-only lines ("11 %") don't count. A test covers it, and the five recordings give the same rows as before.
- [ ] `LabelChecker`'s existing checks run on the final values, so an energy mismatch is judged after a replaced fat value.
- [ ] New `LabelFlag.Reason` cases for replaced, filled and unconfirmed have messages in `message(energyUnit:locale:)` that follow `docs/ui-text.md` (plain sentences, curly apostrophes, energy in the user's unit, amounts with their units).
- [ ] `PendingScanResult` encodes and decodes the new reasons (round-trip test), and an unknown reason still decodes as `.modelUncertain`.
- [ ] Task 1's scoring is told which reasons are corrections (filled, replaced).
- [ ] Tests cover every row of the table, the half-confirmed threshold on both sides, a model with one nutrient only (no unconfirmed flag), kJ-only OCR against a kcal model value, and the no-OCR path.
- [ ] `cd Packages/HealthCore && swift test -Xswiftc -warnings-as-errors` passes, and `bash .github/scripts/check-ui-apostrophes.sh` passes.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/LabelScanning/LabelChecks.swift` (`LabelFlag`, `LabelDraftBuilder`, `LabelChecker`), `LabelNormalizer.swift`, `PendingScanResult.swift`; `docs/ui-text.md`.

## Input Dependencies
Task 5: the OCR row reader.

## Output Artifacts
A draft builder that takes OCR text, and the new flag reasons. Tasks 7, 8, 9 and 10 build on it.

## Implementation Notes
<details>

- OCR values: pass task 5's rows through `LabelNormalizer.normalize(ScannedLabel(nutrients: rows))` and take its `nutrients`. Model values: the normalised model label's `nutrients`. Compare per `Nutrient`. "The same" is equality of the normalised doubles; allow only floating-point noise (for example 1e-9), not a rounding tolerance.
- "Confirmed" means a clear OCR row whose value equals the model's. For nutrient N with a model value and no OCR row: let `others` be the model's nutrient values except N, and `confirmed` those among them that are confirmed. Flag N when `others` is not empty and `confirmed * 2 >= others`.
- Keep the existing API working: `build(from:)` with no OCR arguments is called by `HealthTracker/App/UITestSeed+Barcodes.swift` and many tests. Add defaulted parameters, for example `front: RecognizedPage? = nil, panel: RecognizedPage? = nil`.
- Where to put it: a small `LabelCrossCheck` in its own file that returns the merged nutrient values and its flags, called by `LabelDraftBuilder.build`. `LabelChecker.check` then runs on the merged label, and the missing-Calories flag (`LabelFlag(field: .nutrient(.energy), reason: .missing)`) is added there or in the cross-check, only when OCR text was given. Decide one place and say why in a comment.
- The replaced reason must carry the model's value so the message can give both ("the label's text says 170 mg; the scan read 100 mg" is the idea, wording per `docs/ui-text.md`). Amounts are stored in canonical units (`Nutrient.unit`); format them as the form does. Energy uses the `energyUnit` parameter as `.energyMismatch` does.
- `PendingScanResult.swift` has `LabelFlag`'s hand-written Codable: add the new reason strings and any associated values as new keys. Its `default: reason = .modelUncertain` is how an older app version reads a newer scan; leave it.
- `LabelFlag.Reason` is matched exhaustively in a few places (`RepeatScans` prints `\($0.reason)`; search for `switch reason`). Fix every switch; CI fails on warnings.
- `docs/ui-text.md`: read it before writing the three messages. Add a glossary row only if a message introduces a new term; task 11 owns the docs otherwise.
- Do not add a % Daily Value check, and do not cross-check the serving size (out of scope).
- Test philosophy ("write a few tests, mostly integration"). Write tests for: custom business logic and algorithms; critical user workflows and data transformations; edge cases and error conditions in core functionality; integration points between components; complex validation or calculation logic. Do not write tests for: third-party library and framework functionality; simple CRUD without custom logic; trivial getters/setters and static configuration; obvious functionality that would break immediately if incorrect. Combine related scenarios into one test where it reads well.

</details>
