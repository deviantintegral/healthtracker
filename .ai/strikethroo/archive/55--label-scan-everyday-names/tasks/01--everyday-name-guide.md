---
id: 1
group: "model-instructions"
dependencies: []
status: "completed"
created: 2026-12-07
skills:
  - foundation-models
  - swift-testing
complexity_score: 3
execution_profile: "standard-implementation"
---
# Ask the scan model for the everyday name

## Objective
Change the `name` `@Guide` in `GeneratedLabel` and the matching sentence in `FoundationModelLabelReader.instructions(for:)` so the model suggests the name a shopper would use (product line first, then variety), and update README "Label scanning" step 2 to match.

## Skills Required
Foundation Models guided generation (`@Guide` prompt text) and Swift Testing for the stubbed instruction test.

## Acceptance Criteria
- [ ] The `name` guide asks for the product line shoppers say first, then the variety or flavour, never only a flavour; repeats the brand when it is the product line; never adds a separately printed manufacturer; uses only words printed on the package; in the language the instructions name. One or two short examples ("Doritos Nacho Cheese", "Cheerios Honey Nut").
- [ ] `instructions(for:)` still names the app's language for the product name and states the same rule in one sentence.
- [ ] The `brand` guide is unchanged (brand as printed). No new fields, no second model call; the transcriber prompt is unchanged.
- [ ] `LabelScannerTests` assert the new instruction wording (language plus the everyday-name rule).
- [ ] README.md Label scanning step 2 says the name is the one a shopper would use and the brand is as printed.
- [ ] Verification: `scripts/mac-vm/run.sh packages` (or CI) passes the LabelScanning tests; HealthCore `swift test` still passes on Linux.

## Technical Requirements
`Packages/LabelScanning/Sources/LabelScanning/FoundationModelLabelReader.swift`, `Packages/LabelScanning/Tests/LabelScanningTests/LabelScannerTests.swift`, `README.md`.

## Input Dependencies
None.

## Output Artifacts
New guide and instruction text used by the evaluation and the fixtures' expected names.

## Implementation Notes
<details>
Keep the guide short: the on-device model has a small context. Test only the instruction text callers rely on (language naming and the new rule).
Test philosophy: write a few tests, mostly integration; test custom logic and critical paths, not third-party framework behaviour or trivial getters.
</details>
