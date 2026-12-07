---
id: 1
group: "weight-icon"
dependencies: []
status: "completed"
created: 2026-12-07
skills:
  - swiftui
complexity_score: 1
execution_profile: "docs-and-config"
---
# Swap the body-weight symbol to figure.arms.open

## Objective
Replace `scalemass` with `figure.arms.open` in the three places where it means body weight, leaving the recipe editor's Edit Amount… icon unchanged.

## Skills Required
SwiftUI / SF Symbols.

## Acceptance Criteria
- [ ] `grep -rn scalemass HealthTracker` prints only `HealthTracker/Foods/RecipeEditor.swift`.
- [ ] `grep -rln figure.arms.open HealthTracker` prints exactly `AppSection.swift`, `HealthShortcuts.swift` and `FreshStartSheet.swift`.
- [ ] The app builds without warnings (Mac VM `scripts/mac-vm/run.sh build`, or CI).

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
String literal changes only; no shared constant.

## Input Dependencies
None.

## Output Artifacts
Updated `AppSection.swift`, `HealthShortcuts.swift`, `FreshStartSheet.swift`.

## Implementation Notes
<details>
Edit these lines:
- `HealthTracker/App/AppSection.swift`: `case .weight: "scalemass"` becomes `case .weight: "figure.arms.open"`.
- `HealthTracker/Siri/HealthShortcuts.swift`: the Log Weight shortcut's `systemImageName: "scalemass"` becomes `"figure.arms.open"`.
- `HealthTracker/Backup/FreshStartSheet.swift`: `Label("Weights you entered", systemImage: "scalemass")` uses `"figure.arms.open"`.
Do not touch `RecipeEditor.swift`. No tests are added: the change is static configuration, verified by screenshots.
</details>
