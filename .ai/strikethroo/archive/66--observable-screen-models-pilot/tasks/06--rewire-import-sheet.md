---
id: 6
group: "pr-1-import-sheet"
dependencies: [5]
status: "pending"
created: 2026-12-10
skills:
  - swiftui
  - xcode-ci
complexity_score: 5
execution_profile: "standard-implementation"
---
# Rewire the import sheet to its model (after a "go")

## Objective
Only after the user's recorded "go" (or "go for the import sheet only") at stop 1: link the product into the iOS and macOS app, and make `RecipeImportSheet` draw `RecipeImportSheetModel`, with no visible change.

## Skills Required
SwiftUI; Xcode builds on the Mac VMs.

## Acceptance Criteria
- [ ] `evaluation-report.md` records the user's dated "go" before any change here.
- [ ] `project.yml` lists `HealthScreenModels` only for the iOS and macOS app target; both watch targets list `HealthCore` alone.
- [ ] `RecipeImportSheet.swift` holds the model in `@State`; presentation state stays `@State` and read in the body (`.observes`); words stay in the view, switching over the model's enums with no default case.
- [ ] `scripts/mac-vm/run.sh build`, `ios --changed` and `macos --changed` pass, or exit 75 is recorded.

## Technical Requirements
Reuse the throwaway branch's findings (task 4). Never commit `*.xcodeproj`.

## Input Dependencies
Task 5 and the user's answer.

## Output Artifacts
The rewired view on the PR 1 branch.

## Implementation Notes
<details>
- Plan: "What a model holds, and what stays in the view", "The recipe import sheet's model".
- Accessibility identifiers and text unchanged. Write warning-free code.
</details>
