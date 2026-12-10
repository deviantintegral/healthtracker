---
id: 4
group: "app-ui"
dependencies: [1]
status: "completed"
created: 2026-12-09
skills:
  - swiftui
complexity_score: 3
execution_profile: "standard-implementation"
---
# Add a Package toggle to the food form's other serving sizes

## Objective
Let the user mark one of a food's other serving sizes as its package size, so it appears as the "Package" preset.

## Skills Required
SwiftUI.

## Acceptance Criteria
- [ ] In `HealthTracker/Foods/FoodForm.swift`'s `servingSizesSection`, each serving size row has a `Toggle("Package", …)`. It is on when `draft.servingSizes[index].kind == .package`, and its accessibility identifier is `food-serving-package-<index>`.
- [ ] Turning it on sets that row's kind to `.package` and clears `.package` from every other row, so there is at most one package. Turning it off sets the kind to `nil`.
- [ ] `FoodDraft` creates the label serving (the basis built at `FoodDraft.swift:70`) with `kind: .serving`. Saving keeps the other sizes' kinds (`namedServingSizes` keeps them).
- [ ] Undoing a food edit restores the previous kinds. They live in `servingSizesData`, which `UndoableModels.swift` already covers: confirm that nothing needs to change there.
- [ ] `scripts/mac-vm/run.sh build` passes with no warnings. If it exits 75, say so, and CI verifies it.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
- Files: `HealthTracker/Foods/FoodForm.swift` and `HealthTracker/Foods/FoodDraft.swift`. Follow `docs/ui-text.md` for the label.
- Writes still go through `RecipeStore`, as they do now.

## Input Dependencies
Task 1 (`ServingSize.kind`).

## Output Artifacts
The Package toggle and its identifiers, used by the UI tests in task 5.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Use a custom `Binding<Bool>` in the `ForEach` row. Its getter returns `draft.servingSizes[index].kind == .package`. Its setter, when turning on, clears `.package` from every row and then sets this one; when turning off, it sets the kind to `nil`.
- This task adds no HealthCore logic and no unit tests; the UI tests in task 5 cover it. Say so in your report.
- You can't build on Linux, so use `scripts/mac-vm/run.sh build`. Don't commit: the orchestrator commits.
</details>
