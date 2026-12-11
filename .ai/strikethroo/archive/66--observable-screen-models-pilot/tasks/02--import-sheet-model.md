---
id: 2
group: "candidate-testing"
dependencies: []
status: "completed"
created: 2026-12-10
skills:
  - swift-observation
  - swift-testing
complexity_score: 5
execution_profile: "standard-implementation"
---
# Add the HealthScreenModels target and the import sheet's model

## Objective
Add the `HealthScreenModels` library target and product (with `HealthScreenModelsTests`) to the HealthCore package, and write the recipe import sheet's `@Observable` model and its Linux tests, without touching any view.

## Skills Required
Swift 6 Observation (`@Observable`, `@MainActor`, generics), Swift Testing.

## Acceptance Criteria
- [ ] `Packages/HealthCore/Package.swift` declares the `HealthScreenModels` library product, a `HealthScreenModels` target depending on `HealthCore`, and a `HealthScreenModelsTests` test target, with a comment saying it is the plan 66 pilot and only the iOS and macOS app link it.
- [ ] `Sources/HealthScreenModels/RecipeImportSheetModel.swift` imports only Foundation, Observation and HealthCore; no `ModelContext`, `UndoManager`, `String(localized`, `CGImage`, SwiftUI or SwiftData.
- [ ] The model covers the state and rules listed below, and its tests cover each rule.
- [ ] `cd Packages/HealthCore && swift test -Xswiftc -warnings-as-errors` passes and lists the `HealthScreenModelsTests` suites; nothing in `Sources/HealthCore` changed.
- [ ] `ledger.md` in the plan folder gains a draft import-sheet section: for each UI assertion in `HealthTrackerUITests/RecipeImportTests.swift`, the model test that would replace it, or "stays: wiring/view behaviour" with the reason. (Editor rules in those tests belong to task 3.)

## Technical Requirements
State and rules to move, from `HealthTracker/RecipeImport/RecipeImportSheet.swift`:
- link text; its status via HealthCore `RecipeLink.parse`; whether Import is enabled (`.valid`); whether the invalid-link footer shows (`.invalid` only);
- photos (generic `Photo`, each with a stable id): add, remove by id, whether Read Photos is enabled; the unreadable-photos flag from "chosen count vs read count";
- phase: input, reading, failed(Failure), editing(Result?) with `Result` and `Failure` generic (the app's `RecipeImport` and `RecipeImportError`);
- the last request (link or photos), running a request, Try Again offered only with a last request and a failure that offers retry (not "no recipe on the page/in the photos"; expose as a protocol requirement on `Failure`), Start an Empty Recipe (editing with no result);
- cancel while reading: back to input, and a late result or failure is dropped (a generation token, not `Task.isCancelled` alone);
- a dropped or pasted text that parses as a valid link fills the link field, trimmed.
The import work is injected as one async throwing function from request to result; tests pass a canned one. The model owns the running `Task` and cancels it on a new run and on cancel.

## Input Dependencies
None.

## Output Artifacts
The new target, product and test target; `RecipeImportSheetModel`; its tests; the import-sheet rows of `ledger.md`.

## Implementation Notes
<details>
- Follow the plan sections "The new target", "What a model holds" and "The recipe import sheet's model".
- `@Observable @MainActor final class` generic over photo, result and failure. The initialiser has no side effects. Words stay in the view: the model returns enums and bools, never sentences.
- Linux lacks `String(localized:)`, `UndoManager`, `MeasurementFormatter`. Build in Swift 6 language mode with `-warnings-as-errors`, as CI's Linux job does.
- Precedent: `ScanSlots<Image>`, `IngredientMatch<CandidateID>` in HealthCore.
- Tests: Swift Testing, `@MainActor` suites. Test the late-result drop with a continuation-controlled fake import. One test may show `withObservationTracking` fires on a change.
- Test philosophy: write a few tests, mostly integration. Test custom logic, edge cases and error conditions (cancel then late result, retry rules, invalid link); don't test trivial getters or framework behaviour; combine related scenarios.
- Ledger format: `| UI test | Assertion (line) | Replaced by (target / suite / test) | Wiring assertion kept | Status |`. Draft only; nothing is retired now.
- Touch nothing in `HealthTracker/`, `project.yml`, CI scripts or CLAUDE.md.
</details>
