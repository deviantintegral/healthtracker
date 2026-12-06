---
id: 2
group: "labelscanning"
dependencies: [1]
status: "in-progress"
created: 2026-12-06
skills:
  - swift
  - foundation-models
complexity_score: 4
execution_profile: "standard-implementation"
---
# LabelScanning: on-device recipe name suggester

## Objective
Add a stubbable `RecipeNameSuggester` protocol, its on-device Foundation Models implementation, an optional suggester on `ScanModel` (on-device tier only, never Private Cloud Compute), and a small runner that applies HealthCore's rules (input, timeout, clean-up), with package tests on the stubbed path.

## Skills Required
Swift concurrency, Foundation Models.

## Acceptance Criteria
- [ ] `public protocol RecipeNameSuggester: Sendable { func suggestName(for foods: [String]) async throws -> String? }` in LabelScanning.
- [ ] `FoundationModelRecipeNameSuggester<Model: LanguageModel>` next to `FoundationModelRecipeReader`, one plain-text `LanguageModelSession` request, no tools, no network; no UI framework imports.
- [ ] `ScanModel` gains `public var recipeNameSuggester: (any RecipeNameSuggester)?` with an `init` parameter defaulting to `nil` (existing call sites compile unchanged). `ScanModel.onDevice()` sets it with `SystemLanguageModel.default`. The app's PCC model (`HealthTracker/Scanning/LabelScanService.swift`, `#if HEALTHTRACKER_PCC`) does NOT get one.
- [ ] `public enum RecipeNamer { public static func suggestName(for foodNames: [String], models: [ScanModel]) async -> String? }`: uses only the first `.onDevice` model whose availability is `.available` and that has a suggester; passes `RecipeNameSuggestion.input(foodNames)` (returns `nil` without calling when empty); races the call against `RecipeNameSuggestion.timeout`; returns `RecipeNameSuggestion.clean(answer)`; any thrown error, timeout or unavailability returns `nil`.
- [ ] `Packages/LabelScanning/Tests/LabelScanningTests/RecipeNamerTests.swift` covers: a stub's answer is cleaned and returned with the deduplicated input; unavailable model → nil without calling; a PCC-tier model is never used; a throwing stub → nil; an answer over the length limit → nil. A slow-stub timeout test may use a short injectable timeout (add an internal `timeout:` parameter overload) so the suite stays fast.
- [ ] `scripts/mac-vm/run.sh packages` (or `swift test --package-path Packages/LabelScanning` on a Mac) passes with no warnings. If no VM is free (exit 75), say so in the task report.

## Technical Requirements
Files: `Packages/LabelScanning/Sources/LabelScanning/FoundationModelRecipeNameSuggester.swift` (protocol, implementation, `RecipeNamer`), `LabelScanner.swift` (`ScanModel`), `FoundationModelLabelReader.swift` (`ScanModel.onDevice()`). Apple-only package; it can't build on Linux — verify on the Mac VM (`scripts/mac-vm/run.sh packages`, see `docs/mac-vm.md`). CI fails on any warning.

## Input Dependencies
Task 1: `RecipeNameSuggestion` (`input`, `clean`, `timeout`) in HealthCore.

## Output Artifacts
`RecipeNameSuggester`, `FoundationModelRecipeNameSuggester`, `ScanModel.recipeNameSuggester`, `RecipeNamer.suggestName(for:models:)` for the app (task 4).

## Implementation Notes
<details>
<summary>Details</summary>

- Read CLAUDE.md first (label scanning rules: no network unless a build-flagged tier, model tiers through `LanguageModel`, never auto-save AI output).
- Follow `FoundationModelRecipeReader`'s style. Instructions along the lines of: "You name dishes. Given the foods eaten together, reply with a short, natural dish name in title case, such as Chicken Caesar Salad. Reply with the name only." Prompt: the foods one per line.
- `let response = try await session.respond(to: prompt)`; return `response.content`. Check the exact API with the existing reader code (it uses `session.respond { ... }` with a builder; plain `respond(to: String)` exists too).
- Timeout: `withTaskGroup(of: String?.self)` adding the suggester call (catching errors to `nil`) and `try? await Task.sleep(for: timeout); return nil`, take the first result, `group.cancelAll()`. Make sure it compiles warning-free under Swift 6 strict concurrency (the suggester is `Sendable`).
- Test philosophy: write a few tests, mostly integration. Cover the runner's decisions with stubs (the real model can't run on CI or the VMs). Don't test framework behaviour.
- Never run `osascript` on a VM guest. Exit 75 from `run.sh` means no VM was free: report it rather than waiting.
</details>
