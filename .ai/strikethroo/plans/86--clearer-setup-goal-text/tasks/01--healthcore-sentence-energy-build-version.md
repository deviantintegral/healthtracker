---
id: 1
group: "healthcore"
dependencies: []
status: "completed"
created: 2026-12-22
skills:
  - swift
  - swift-testing
complexity_score: 3
execution_profile: "standard-implementation"
---
# Energy in Sentences and the Build Number

## Objective
Add the two formatting rules to HealthCore, tested on Linux.

## Skills Required
swift, swift-testing

## Acceptance Criteria
- [x] `EnergyUnit` has a sentence form: "1,730 calories", "1 calorie", and for kilojoules "7,238 kJ".
- [x] `BuildVersion.display` takes a build number: a valid commit wins ("0.1.0 (abc1234)"), else a non-empty build ("0.1.0 (202612221930)"), else "0.1.0".
- [x] `cd Packages/HealthCore && swift test` passes, with new cases for both.

## Technical Requirements
`Packages/HealthCore/Sources/HealthCore/Nutrition/NutrientValues.swift` (`EnergyUnit`), `Settings/BuildVersion.swift`, `Siri/SiriAnswers.swift`.

## Input Dependencies
None.

## Output Artifacts
`EnergyUnit`'s sentence function and `BuildVersion.display(marketingVersion:build:commit:)`, for tasks 3 and 4.

## Implementation Notes
<details>
<summary>Guidance</summary>

- Look at how `SiriAnswers` words energy. Share one implementation if its output doesn't change; otherwise leave Siri alone. Take the locale as a parameter with a default so tests are fixed.
- Round to whole numbers as `EnergyUnit.format(kilocalories:)` (app, `Shared/Units.swift`) does. Keep that function: figures still use it.
- Write a few tests, mostly integration: custom rules and critical flows only. Extend an existing test rather than adding an app launch. Never relaunch only to change the colour scheme (`setAppearance(_:in:)`). Screenshot-only tests are named `testEvidence…`.
- Follow `CLAUDE.md` and `docs/ui-text.md`: curly apostrophes, Canadian English, no build warnings. A view whose control sets presentation state must read it (`.observes(…)`).
- Linux can't build app code. Check with `scripts/mac-vm/run.sh build` and the named UI test classes; exit 75 means no VM, so say it's untested.
- Never mention recordings, transcripts, or who gave the feedback, in code, commits or docs.
</details>
