---
id: 9
group: "scanning-model"
dependencies: []
status: "completed"
created: 2026-12-24
skills:
  - swift
  - foundation-models
complexity_score: 4
execution_profile: "standard-implementation"
---
# On-device header suggestions

## Objective
Add the model task the user chose: for column headers the fixed rules don't recognise, the on-device model suggests one nutrient or none. It never reads a value.

## Skills Required
Swift in `Packages/LabelScanning` with Apple's Foundation Models guided generation, following the package's existing reader pattern.

## Acceptance Criteria
- [x] `MenuHeaderQuestion` (`header: String`, `samples: [String]`, up to three cells from the column) and a `MenuHeaderReader` protocol (`suggestions(for: [MenuHeaderQuestion]) async throws -> [String: Nutrient]`, keyed by header; a header with no fitting nutrient is absent) are public in `Packages/LabelScanning`.
- [x] `ScanModel` gains an optional `menuHeaderReader`, wired to a Foundation Models implementation in `ScanModel.onDevice()` the way the recipe reader is; the implementation uses guided generation constrained to the `Nutrient` cases plus "none", sends only the headers and samples, and stays inside `PromptBudget`.
- [x] `MenuHeaderSuggester` (like `RecipeScanner`) is what the app calls: it returns `.suggestions([String: Nutrient])`, or `.unavailable(ScanUnavailableReason)` when `ModelTierSelector` reports no usable tier, and returns an empty result without calling the model when given no questions. A model error is returned as no suggestions, never thrown to the user as a failure of the import.
- [x] A stub reader for tests and for the app's stub mode maps "Roughage (g)" to `.dietaryFiber` and leaves "Smart Pts" out.
- [x] Package tests with the stub cover: suggestions are returned keyed by header; unknown headers are absent; no questions means no model call; an unavailable tier returns `.unavailable`; a throwing reader yields no suggestions.
- [x] An opt-in evaluation test, run only when `LABEL_SCANNING_EVALUATION=1`, asks the real model about a committed list of at least ten awkward headers with the expected nutrient or none (for example "Roughage (g)", "Salt (Na) mg", "Energy value", "Smart Pts", "Contains Nuts", "Glucides nets") and reports the score; it is skipped in CI.
- [x] Verification: `scripts/mac-vm/run.sh packages LabelScanning` passes (exit 75: say so and rely on CI); `grep -rn "URLSession\|import WebKit" Packages/LabelScanning/Sources` prints nothing.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- LabelScanning is Apple-only (Vision, Foundation Models) and never imports UI frameworks or makes network calls. Add model tiers only through the existing `ScanModel` and `LanguageModel` protocol route.
- Read `RecipeScanner.swift`, `FoundationModelRecipeReader.swift`, `FoundationModelRecipeNameSuggester.swift`, `ModelSelection.swift` and `LabelScanner.swift` (the `ScanModel` struct) and copy their shape: protocol, optional property, on-device wiring, a scanner type that handles tiers.
- Apple Intelligence doesn't run in CI or the Mac VMs: the real model is unverified here. Say so in the report.

## Input Dependencies
None (it uses only `Nutrient` from HealthCore).

## Output Artifacts
`MenuHeaderSuggester`, `MenuHeaderQuestion`, the stub reader, for task 12.

## Implementation Notes
<details>

Read `CLAUDE.md` first; its rules bind this task. Plan: `.ai/strikethroo/plans/90--restaurant-menu-import/plan-90--restaurant-menu-import.md`. UI and spoken text follows `docs/ui-text.md` (curly apostrophes, one … character, Title Case for buttons). CI fails on any build warning.

- Files: `MenuHeaderReader.swift` (protocol, question, suggester, stub) and `FoundationModelMenuHeaderReader.swift`; tests in `Tests/LabelScanningTests/MenuHeaderSuggesterTests.swift`; the evaluation beside `EvaluationTests.swift`, following how it reads its environment variable and skips.
- Prompt text is not shown to people, so it keeps straight apostrophes; if the apostrophe check flags it, add the file to `.github/scripts/ui-apostrophe-allowlist.txt` with a reason, as the other prompts are.
- The instructions should say: each header is a column heading from a restaurant's nutrition table; answer with the one nutrient the column holds, or none for anything else (allergens, points, prices, percent daily values, item counts); never guess from the numbers alone.
- Keep the unavailable reason's existing messages; the app chooses its own wording for the preview ("These columns weren't read").

Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and error conditions in core functionality, integration points and complex validation; do not test framework behaviour, simple CRUD, trivial getters/setters, static configuration or anything that would break immediately if wrong. Combine related scenarios into one test where it reads well; favour critical-path coverage over per-method tests. Use Swift Testing (`@Test`, `#expect`) in packages.

</details>
