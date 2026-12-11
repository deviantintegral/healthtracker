---
id: 4
group: "candidate-testing"
dependencies: [2]
status: "completed"
created: 2026-12-10
skills:
  - swiftui
  - xcode-ci
complexity_score: 5
execution_profile: "standard-implementation"
---
# Check the view side on a Mac VM (throwaway branch)

## Objective
Turn the one risk Linux can't see into a finding: on a throwaway branch that is never merged, bind the import sheet to its model just far enough to exercise `@Bindable` text, a model-enabled button, the model held in `@State` across re-renders, and the camera, Photos and file presenters on macOS (issue #34), then run the VM's `build` job and `RecipeImportTests` on macOS and iPhone.

## Skills Required
SwiftUI state ownership; Xcode builds via `scripts/mac-vm/run.sh`.

## Acceptance Criteria
- [ ] Branch `throwaway/66-view-check` (from task 2's commit) adds the product to the iOS and macOS app target in `project.yml` and rewires `RecipeImportSheet.swift` to the model.
- [ ] `scripts/mac-vm/run.sh build` result recorded (pass or fail, warnings). Then `RecipeImportTests` on `ios` and `macos` recorded (see `docs/mac-vm.md` for how to select classes).
- [ ] If `run.sh` exits 75, record "unverified: no VM available" with the time. That is not a failure.
- [ ] Findings (what compiled, warnings, sendability, presenter behaviour) written for the stop 1 report. The branch is never opened as a PR and never merged.

## Technical Requirements
`docs/mac-vm.md`, `scripts/mac-vm/run.sh`. Check whether the script needs a pushed ref.

## Input Dependencies
Task 2's model.

## Output Artifacts
VM results and findings for the stop 1 report.

## Implementation Notes
<details>
- Keep presentation state (`cameraShown`, `photosPickerShown`, `fileImporterShown`, `capturedPhoto`, `pickerItems`, `canTakePhoto`) as `@State` in the view and keep the `.observes(...)` lines.
- Hold the model in `@State`; the import work needs `modelContext`, which the initialiser can't see, so pass the work when running. Record the approach.
- `RecipeImportError` gains the model's retry requirement in the app.
- No visible UI or text change; accessibility identifiers unchanged. Never commit `*.xcodeproj`.
</details>
