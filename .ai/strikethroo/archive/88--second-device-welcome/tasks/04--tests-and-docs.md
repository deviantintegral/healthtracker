---
id: 4
group: "verification"
dependencies: [2, 3]
status: "completed"
created: 2026-12-22
skills:
  - xcuitest
  - technical-writing
complexity_score: 4
execution_profile: "standard-implementation"
---
# UI tests, evidence and documentation

## Objective
Prove each path with UI tests and screenshots, and document the behaviour.

## Skills Required
XCUITest; concise documentation.

## Acceptance Criteria
- [x] `WelcomeTests` covers: data arrives (Mac: the app; iPhone: Apple Health alone, then the app), no data gives the full welcome, Set Up Now gives the full welcome, and connecting fills an empty height but keeps a saved one.
- [x] A `testEvidence…` test shoots the check and the Apple Health page alone in light and dark, switching with `setAppearance(_:in:)`.
- [x] `scripts/mac-vm/run.sh ios --changed` and `macos --changed` pass.
- [x] README and `docs/ui-text.md` are updated as the plan's Documentation section says.

## Technical Requirements
README "UI test selection" naming. `WelcomeTests` only.

## Input Dependencies
Tasks 2 and 3 and their launch arguments.

## Output Artifacts
Tests, screenshots and docs for the PR.

## Implementation Notes
<details>
Write a few tests, mostly of whole flows: don't test frameworks, getters or static text. Reuse the helpers in `WelcomeTests` and `UITestSupport`. Prefer one launch per path, and don't relaunch only to change the colour scheme. Wait on elements, never on fixed sleeps.

README: Welcome and tips, "Kept on the device", the Apple Health permissions paragraph, and two steps in the two-device checklist (first launch on a Mac after an iPhone; first launch on an iPad). `docs/ui-text.md`: the Welcome entry.
</details>
