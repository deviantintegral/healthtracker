---
id: 3
group: "display"
dependencies: [1, 2]
status: "completed"
created: 2026-12-06
skills:
  - swiftui
  - xcuitest
complexity_score: 4
execution_profile: "standard-implementation"
---
# Settings Version row, Mac About command, AboutVersionTests and docs

## Objective
Show the formatted version in Settings > About and the Mac About window, test it, and document it.

## Skills Required
swiftui, xcuitest.

## Acceptance Criteria
- [ ] `Bundle.displayVersion` uses `BuildVersion.display`; the Version row has the identifier `settings-version`.
- [ ] macOS: `CommandGroup(replacing: .appInfo)` "About HealthTracker" opens the standard panel, passing `applicationVersion` only when there is a hash.
- [ ] `AboutVersionTests`: a gate test asserting the regex on iOS and macOS, and a `testEvidence…` test that screenshots the row (and the Mac About panel) using `setAppearance(_:in:)`; both pass on the Mac VM with `-only-testing:`.
- [ ] README, the CLAUDE.md exception and `docs/mac-vm.md` are updated.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
SwiftUI `Commands`, `NSApplication.orderFrontStandardAboutPanel(options:)`.

## Input Dependencies
Tasks 1 and 2.

## Output Artifacts
The UI and the screenshots for the PR.

## Implementation Notes
<details>
Use the helpers in `UITestSupport.swift`; no swipes and no predicate expectations. Test philosophy: write a few tests, mostly integration.
</details>
