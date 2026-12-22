---
id: 7
group: "healthcore-cross-check"
dependencies: [6]
status: "pending"
created: 2026-12-22
skills:
  - swift
  - swift-testing
complexity_score: 3
execution_profile: "standard-implementation"
---
# Flag name and brand words that aren't on the package

## Objective
When the model's name or brand uses a word the photos' OCR text doesn't contain, flag that field and name the word. Never change the name or brand.

## Skills Required
swift (HealthCore's label rules), swift-testing.

## Acceptance Criteria
- [ ] With OCR text given to `LabelDraftBuilder`, each word of the name and of the brand is looked for in the text of both photos (transcript, lines and table rows), ignoring case, accents and punctuation (`foldedWords`).
- [ ] A field with one or more missing words gets one flag whose message names the missing words, following `docs/ui-text.md`. The name and brand values are unchanged.
- [ ] The check is skipped when the front photo has no OCR text, and when no OCR text is given.
- [ ] `PendingScanResult` encodes and decodes the new reason (round-trip test).
- [ ] Tests cover: "Doritos Stand in Stuff Taco" against front text without "Doritos" (name flagged, message names "Doritos"); a name whose words are all printed, in another order and case (no flag); accents ("Crème" against "CREME"); a brand with a missing word; an empty front page (no flag).
- [ ] `cd Packages/HealthCore && swift test -Xswiftc -warnings-as-errors` and `bash .github/scripts/check-ui-apostrophes.sh` pass.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`LabelChecks.swift`, `PendingScanResult.swift`, `LabelText.swift` (`foldedWords`), `docs/ui-text.md`.

## Input Dependencies
Task 6: `LabelDraftBuilder` taking OCR text, and the pattern for a new flag reason.

## Output Artifacts
The grounding flag, used by tasks 8, 9 and 10.

## Implementation Notes
<details>

- Build one set of folded words from the front and panel pages (`transcript`, `prominentLines`, and every table cell). A name word is grounded when it is in the set.
- The plan says the check "is skipped when there's no OCR text to check against". The name and brand are printed on the front, so skip when the front page is empty; when it has text, also accept words found only in the panel's text.
- Words are compared whole. "Oldelpaso" against OCR text "OLD EL PASO" is not grounded, so it is flagged; that is intended. Do not add fuzzy or joined-word matching.
- One new reason, carrying the missing words in the order they appear in the field. Follow how task 6 added reasons in `LabelChecks.swift` and `PendingScanResult.swift`.
- This check can't catch a wrong choice among printed words ("Family Recipe" as a brand). Don't try to: task 9's instruction change covers it.
- Test philosophy ("write a few tests, mostly integration"). Write tests for: custom business logic and algorithms; critical user workflows and data transformations; edge cases and error conditions in core functionality; integration points between components; complex validation or calculation logic. Do not write tests for: third-party library and framework functionality; simple CRUD without custom logic; trivial getters/setters and static configuration; obvious functionality that would break immediately if incorrect. Combine related scenarios into one test where it reads well.

</details>
