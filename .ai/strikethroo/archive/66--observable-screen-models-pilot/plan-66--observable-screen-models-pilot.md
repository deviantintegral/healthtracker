---
id: 66
summary: "Pilot Linux-testable @Observable screen models for the recipe import sheet, then the recipe editor, in a new HealthCore package target, measured against a bar set in advance (2 gate UI tests and 25% of those screens' UI-test seconds), ending in a report and a drafted rule for the user to accept or reject"
created: 2026-12-10
---

# Plan: Observable Screen Models Pilot

## Original Work Order

> a 4th plan for the Observable conversion candidate testing, evaluation, and implementation.

Context given with the work order (the 2026-12-10 process investigation): agents spend most of their time waiting on Mac-only UI tests. Screen behaviour (form validation, button enablement, sheet and navigation state, field editing rules) lives in SwiftUI views as `@State`, where only a 20 to 100 second XCUITest can check it. The proposal is to move that presentation logic into `@Observable` models that build and test on Linux, starting with a pilot that measures how many UI tests it retires before anything becomes a convention. The user is new to `@Observable` and asked whether it is best practice. The answer given: the macro is Apple's standard tool for state outside a view; moving screen logic into models is a common but contested pattern; the case for it here is specific to this project's Linux-first test loop.

Boundaries given with the work order: plan 63 owns CI and test selection, plan 64 owns the Mac VM scripts, and plan 65 owns the UI gate suite's time budget and rewriting UI tests without app refactors. Plan 66 changes app code for the pilot screens, adds Linux tests, and retires or slims only the UI tests those new tests make redundant.

## Plan Clarifications

"User" rows were answered by the user on 2026-12-10. "Planner" rows were decided in planning from those answers and CLAUDE.md, taking the conservative option; they are listed so the user can check them.

| Question | Answer |
| --- | --- |
| **User.** Which screen does the trial convert? | **The recipe import sheet first, then a pause and a report, then the recipe editor.** The user was told the honest expectation: the best case retires about 8% of the iPhone gate time, so the case rests mostly on future features needing fewer UI tests. |
| **User.** Where do the models live? | **A new target inside the HealthCore package, linked only by the iPhone and Mac app.** The same Linux test job runs its tests. HealthCore itself stays Foundation-only. The watch app carries none of it. |
| **User.** Who decides whether this becomes a project rule? | **The user.** The plan ends with the numbers and a drafted CLAUDE.md rule to accept or reject. The converted screens stay either way. The user did not choose auto-adopting the rule or reverting on a miss. |
| **User.** What counts as success? | **At least 2 gate UI tests retired and 25% of the pilot screens' UI-test seconds saved, on both iPhone and Mac, with no conversion bug reaching `main`.** |
| **User.** Scope check. | Approved: "Three stages. Candidate testing: record the baseline and build the models with Linux tests, without touching views. Evaluation: a go/no-go before views are rewired, then a report against the bar (2 tests and 25%). Implementation: rewire the import sheet, pause and report, then the recipe editor; writes, undo and sheet presentation stay in the views; only those screens' redundant UI tests are retired, keeping one journey each. No visible UI or text changes, no schema or backup changes, no new dependencies." |
| **User.** Is backwards compatibility needed? | None requested. Nothing user-visible, stored or exported changes. |
| **Planner.** Who makes the go/no-go before views are rewired, and what does "pause and report" mean for an executing agent? | **The user decides both.** Each is a stop: the agent writes the report, sends it, and starts nothing from the next stage until the user's answer is recorded in the report file. No agent or coordinator answers for the user. What each report holds is under "The three stops". |
| **Planner.** How does this map to pull requests? | **Two pull requests, one per screen.** Each holds that screen's model, Linux tests, view change and UI-test retirements. The first also adds the target, the map line and the CLAUDE.md line. CLAUDE.md's "one plan, or one fix, per PR" allows this: each screen is one self-contained change, and the pause between them, and the user's "the converted screens stay either way", need the import sheet to merge by itself. The editor's model waits on a branch with no pull request until the first has merged (pull requests here are never stacked), so a stop leaves no unused code on `main`. |
| **Planner.** What does CLAUDE.md say during the pilot? | **One descriptive line: the target exists, what it holds, what may go in it, and that it is a pilot.** That is not the adopt-as-a-rule decision. The proposed rule is drafted in the final report and is not written into CLAUDE.md by this plan. |
| **Planner.** What is the target called? | `HealthScreenModels`, with tests in `HealthScreenModelsTests`, beside `HealthCoreReferenceData` in the HealthCore package. |
| **Planner.** Which UI tests are "the pilot screens' UI tests"? | The gate tests of `RecipeImportTests`, `RecipeTests` and `MealRecipeTests`: the classes that assert these two screens' behaviour. `RecipeSharingTests` and `FoodsWeightInspectorTests` open the editor in passing; they run as wiring checks and are not in the measured pool. |
| **Planner.** How are "retired" and "seconds saved" counted? | A retired test is a gate test function deleted from those three classes, net of any gate test this plan adds to them, counted per platform. Seconds are those classes' gate seconds in a full CI run before and after. A test on plan 63's quarantine list counts on neither side. Details are under "Measuring against the bar". |
| **Planner.** What is "a conversion bug reaching `main`"? | A behaviour defect caused by one of this plan's pull requests and found after it merged. Defects caught before merge are recorded but don't fail the bar. |
| **Planner.** Does navigation state move into the models? | No. The editor's navigation path holds stored foods, and the user was told presentation stays in the views. The models take the results (an ingredient added, an amount changed). |
| **Planner.** What happens to screenshots a retired test took? | They move to the class's evidence tests, which are outside the gate. None is dropped silently. |

## Executive Summary

This plan runs a trial, with a result that can go either way. It moves the state and rules of two screens, the recipe import sheet and then the recipe editor, out of their SwiftUI views into `@Observable` model classes that build and test on Linux. An `@Observable` model is a plain Swift class that holds a screen's state and rules; the screen only draws it. A Linux test of such a model ran in about 7 milliseconds in planning's spike. The UI tests that check the same rules today take 33 to 179 seconds each on CI's iPhone simulator.

The work has three stages with three stops for the user. Candidate testing records the baseline and builds both models with Linux tests, touching no view. The user then gives a go or no-go. Implementation rewires the import sheet, stops with measured numbers, and rewires the recipe editor only if the user says to continue. The final report judges the result against a bar fixed now: at least 2 gate UI tests retired and 25% of these screens' UI-test seconds saved on both iPhone and Mac, with no conversion bug reaching `main`. It also carries a drafted CLAUDE.md rule, which the user accepts or rejects. The converted screens stay either way.

The expectation is modest and is part of the plan. Planning's estimate is 1 to 4 tests retired. The best case saves about 8% of the iPhone gate's time, and the two firmest candidates alone would miss the 25% line on the Mac. Most of what the long recipe tests do is prove that the screens are wired to the store, which no model test replaces. So the bar can be missed, and the direct saving is small even when it is met. The larger claim, that future features would need fewer UI tests, is not something this pilot can measure; the report says what it did and did not show.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| `RecipeImportSheet` keeps its link, photos, phase, last request and running task in 12 `@State` properties. Its rules (when Import is enabled, when Try Again is offered, what Cancel does to a late result) are in the view. | A model in `HealthScreenModels` holds that state and those rules. The view draws it, presents the camera and pickers, and runs the import the model asks for. | These rules can only be checked by `RecipeImportTests` today (79 to 111 s per test on iPhone). |
| `RecipeEditor.swift` has 27 `@State` properties. When Save is enabled, whether the form differs from the saved recipe, ingredient moves and removals, the photo-load guard and the import review's bookkeeping are in the view. | A second model holds them. The view keeps navigation, presenters, focus and text selection, and performs the save through `RecipeStore.save` inside `ModelContext.edit(undoManager:_:)`. | The same, across `RecipeTests`, `RecipeImportTests` and `MealRecipeTests`. |
| HealthCore holds pure rules: 57 files that import only Foundation, no classes. Screen state has no Linux-testable home. | A new target, `HealthScreenModels`, in the HealthCore package imports Foundation, Observation and HealthCore. HealthCore is unchanged. | The user's choice. HealthCore stays Foundation-only and the watch app carries no screen code. |
| A change under `Packages/HealthCore/` selects only `SmokeTests`. | A change to the new target's sources selects the recipe UI classes. | Without its own map line, a model change would run no UI test of the screen it drives. |
| 9 gate tests on iPhone and 10 on macOS assert these screens' behaviour: 691 s and 335 s in the planning baseline. | Tests whose every assertion is now held by a Linux test are retired. Each screen keeps one journey. | This is what the bar measures. |
| No measured answer to "does this pattern pay off here?" | A report with the numbers against the bar, the costs, and a drafted rule. | The user decides on evidence, not on a proposal. |
| CLAUDE.md doesn't mention screen models. | One descriptive line about the pilot target. No rule telling agents to write screen models. | Other agents must know the target exists; adopting it as a rule is the user's decision. |

### Background

**Where the figures come from.** Per-test durations in the logs of the green nightly run 48470897066 (commit `d48bdfa`), the same run plan 65 uses. They are CI runner seconds. Planning's scripts and spike are in `/home/andrew/.claude/jobs/b1eca188/tmp/plan66/` on the planning VM, which may not exist when this plan runs. The plan doesn't depend on them: its first stage measures again.

| Gate test | iPhone | macOS |
| --- | --- | --- |
| `RecipeImportTests.testImportFromALinkResolveAndSave` | 111 s | 49 s |
| `RecipeImportTests.testHandMadeRecipeMethodAndLink` | 109 s | 43 s |
| `RecipeImportTests.testImportFromPhotosAndAPageWithoutARecipe` | 79 s | 33 s |
| `RecipeTests.testBuildNestedRecipesLogAndRecalculate` | 179 s | 83 s |
| `RecipeTests.testStaleIngredientIsFlaggedUntilFixed` | 50 s | 23 s |
| `RecipeTests.testRecipePhotoAndRating` | 44 s | 37 s |
| `MealRecipeTests.testSaveMealAsRecipeWithSuggestedName` | 44 s | 17 s |
| `MealRecipeTests.testDefaultNameWithoutAppleIntelligenceDeletedFoodAndCancel` | 42 s | 16 s |
| `MealRecipeTests.testTypedNameIsKept` | 33 s | 21 s |
| `MealRecipeTests.testMacSelectedFoodsAndShortcut` | not run | 14 s |
| **The pool** | **691 s, 9 tests** | **335 s, 10 tests** |

- The whole gate was 3,224 s on iPhone (both shards) and 2,029 s on macOS, so the pool is about 21% and 17% of it.
- 25% of the pool is about 173 s on iPhone and 84 s on macOS.
- `RecipeEditor.swift` is 800 lines and has been changed by 9 pull requests; `RecipeImportSheet.swift` is 382 lines and 2 pull requests.

**What planning expects to retire.** Reading the tests, 1 to 4 could go:

- `testHandMadeRecipeMethodAndLink` is the firmest. It checks that an invalid link disables Save (the editor model) and that a typed method and link are saved (HealthStore's `RecipeStoreTests` already hold that).
- `testImportFromPhotosAndAPageWithoutARecipe` is partly sheet rules (a page with no recipe offers an empty recipe but not Try Again) and partly a pipeline check with the stubbed scanner, which a model test can't hold.
- `testDefaultNameWithoutAppleIntelligenceDeletedFoodAndCancel` is possible. `testTypedNameIsKept` depends on focus and text selection and probably stays.
- The best case, all four, is 263 s on iPhone and 113 s on macOS: 38% and 34% of the pool, and about 8% and 6% of the whole gate.
- The two firmest together are 188 s and 76 s: 27% of the pool on iPhone, but 23% on macOS, under the line.

These are readings, not measurements. They are here so the bar's verdict is not a surprise in either direction.

**The spike.** A scratch package outside the repository depended on HealthCore by path and held sketches of both models with 10 tests.

- It built with no warnings in Swift 6 language mode under `-warnings-as-errors`, as CI's Linux job builds HealthCore.
- Cold build with HealthCore: 24 s. Edit a model and see the tests pass: about 6 s. Each model test: about 7 ms.
- `@Observable` with `@MainActor`, on a generic class, compiled and ran. `withObservationTracking` reported a change, which is the mechanism SwiftUI redraws through.
- Not available on Linux with Swift 6.4.3: `String(localized:)`, `LocalizedStringResource`, `Measurement.formatted`, `MeasurementFormatter`, `AttributedString(markdown:)` and `UndoManager`. `Locale.current` is `en_001`. `CGImage`, SwiftData's types, `Binding`, `TextSelection` and `FocusState` are Apple-only.

The consequence shapes the design. Models return values and enums, and views turn them into words, as `docs/ui-text.md` rule 14 requires whole sentences to go through `String(localized:)`. Views own undo. A model test can check that the failure is "no recipe on the page"; it can't check the sentence the user reads. Wording checks stay where they are.

**What the spike could not show.** The view side. `@Bindable`, a model held in `@State`, and the rule from issue #34 (a view whose toolbar button presents a sheet must read the presentation state in its body) can't be compiled or run on Linux. This is an explicit unverified risk until the Mac VM check in candidate testing.

**Precedents in the code.**

- `ScanSlots<Image>` in HealthCore is generic over the image type so its rules are tested on Linux; the app uses `CGImage`. `IngredientMatch<CandidateID>` does the same for a stored food's identifier.
- `WeightGoalStatus.load`, `TrendReport` and `QuickLogging` hand screens plain values assembled from the store; "screens only draw its result".
- `Onboarding` (plan 62) is an `@Observable` class in the app that only stores what HealthCore's `OnboardingRules` decide.
- `FoodDraft`, `AmountOptions` and `RecipeImportReview` are value types that already hold screen state, but sit in the app target, where only a Mac can test them.

So the question is less "`@Observable` or not" than "where does screen state live". Some of what moves may turn out to need only a struct. The report records which.

**Sibling plans.**

- Plan 63 (`.ai/strikethroo/plans/63--shorter-pr-ci/`) replaces run-everything on pull requests with a core set and a time cap, runs the full gate on `main` every 4 hours and nightly, and adds a quarantine list for tests that fail on unchanged `main`. It owns `ui-test-selection.sh`. It says the map supports a line naming specific classes unchanged, and that plan 66 adds its own. It expects `RecipeImportTests.testImportFromALinkResolveAndSave` to meet its quarantine rule (it exceeded the 5-minute allowance in three runs on `main`), to be confirmed when it runs.
- Plan 65 (`.ai/strikethroo/plans/65--ui-gate-test-time-budget/`) leaves the structure of `RecipeImportTests`, `RecipeTests`, `MealRecipeTests` and `RecipeSharingTests` to this plan and changes only the helper loops in those files. It does not merge `RecipeImportTests`' tests, because merged they would pass the 5-minute allowance. It deletes a UI assertion only where a package test already holds the rule, and lists the others as candidates for this plan's follow-up. It keeps `ui-test-durations.txt` and adds `ui-test-budget.txt`.
- Plan 64 owns `scripts/mac-vm/`. This plan uses those scripts and doesn't change them.

## Architectural Approach

```mermaid
flowchart TD
    B[Record the baseline from a full run on main] --> M[Build both models and their Linux tests. No view changes]
    M --> V[Mac VM check of the view side on a throwaway branch]
    V --> S1{{Stop 1: go/no-go report. The user decides}}
    S1 -->|no-go| R[Final report. Nothing merged]
    S1 -->|go| P1[PR 1: target, map line, CLAUDE.md line, import sheet model, view change, retirements]
    P1 --> S2{{Stop 2: import sheet report with measured numbers. The user decides}}
    S2 -->|stop| R2[Final report on the import sheet alone. Editor branch left unmerged]
    S2 -->|continue| P2[PR 2: recipe editor model, view change, retirements]
    P2 --> F[Full run on main, measured against the bar]
    F --> S3{{Stop 3: final report with the verdict and a drafted rule. The user accepts or rejects}}
```

### The new target

**Objective**: Give screen models a home that Linux builds and tests, without changing what HealthCore is.

`HealthScreenModels` is a target and a library product in `Packages/HealthCore/Package.swift`, beside `HealthCoreReferenceData`, with a test target `HealthScreenModelsTests`. It depends on the `HealthCore` target and imports only Foundation, Observation and HealthCore. Observation ships with the Swift toolchain, so this adds no dependency.

- The required "HealthCore (Linux)" job already runs `swift test -Xswiftc -warnings-as-errors` in `Packages/HealthCore`, so it runs the new tests with no workflow change.
- `project.yml` adds the product to the iOS and macOS app target's HealthCore products. The watch targets keep `HealthCore` alone. HealthStore, HealthIntents, HealthSync and LabelScanning don't link it.
- The `HealthCore` target gains nothing: no Observation import, no class, no `@MainActor`.
- Rules that need no screen state still belong in HealthCore. The new target is for state that changes as the user works a screen, and the rules that read it.

### What a model holds, and what stays in the view

**Objective**: Draw one line both screens follow, so the pilot tests a pattern and not two one-off refactors.

A model is an `@Observable`, `@MainActor` class. The view creates it once and holds it; fields bind to its properties.

| In the model | In the view |
| --- | --- |
| The values the user edits, and state derived from them (can save, has unsaved changes, which error state applies) | Words: every label, message and alert, through `String(localized:)` or `LocalizedStringKey` |
| Transitions (start an import, cancel, try again, add or move an ingredient, a photo load starting and finishing) | Presentation: sheets, the camera, Photos pickers, file panels, alerts, the navigation path, focus and text selection |
| What to do next, as a value (the request to import, the values to save) | Doing it: calling the import service, and every write, through the existing HealthStore helpers inside `ModelContext.edit(undoManager:_:)` |

Three rules follow from CLAUDE.md and the spike:

- **No Apple-only type reaches a model.** A photo, a stored food or an ingredient draft that holds one is a generic parameter, as `ScanSlots<Image>` does it. Tests use plain stand-ins.
- **Models never write and never see a `ModelContext` or an `UndoManager`.** The editor's Save stays one `ModelContext.edit` around `RecipeStore.save`, with the window's undo manager and its action name, exactly as now. Reference foods are still copied only by `RecipeStore.save` through `ReferenceFoodStore`.
- **Presentation state stays `@State` in the view and is read in its body** (`.observes`), so issue #34's rule and the one-presenter rule from issue #56 are untouched.

A model's initialiser has no side effects, because SwiftUI may construct a view's initial state more than once.

### The recipe import sheet's model

**Objective**: Move the sheet's phase machine and its enablement rules to Linux.

The model holds the link text, the added photos, whether some chosen items couldn't be read, the phase (input, reading, failed, hand over to the editor) and the last request. It decides whether the link can be imported (HealthCore's `RecipeLink`), whether there are photos to read, whether Try Again is offered for a failure, and that cancelling drops a late result. It is generic over the photo, the import's result and the failure, so `CGImage`, the app's `RecipeImport` (which holds HealthStore drafts) and the app's error type with its localised messages stay in the app.

The view passes in the work of an import as one function: `RecipeImportService` and the matching against the store. Tests pass a canned one. Nothing is saved by an import, as now: it only pre-fills the editor.

The view keeps the camera, Photos picker, file importer, drop and paste handling, whether a camera is available, and the stub's sample buttons.

### The recipe editor's model

**Objective**: Test the pattern on a screen backed by stored data, which most of the app's screens are.

The model holds the name, servings, cooked weight, ingredients, method, source link, rating, the photo thumbnail and its loading token, and the import review (lines still without a food, and where each resolved line goes). It decides whether Save is enabled, whether the form differs from the saved recipe (which gates Share), ingredient moves and removals, resolving or removing an imported line, that a stale photo load can't replace a newer one, and whether a suggested name replaces the default (through HealthCore's `RecipeNameSuggestion`). It computes the live nutrition summary with `RecipeCalculator`.

The boundary with SwiftData is the point of this stage:

- The model is generic over the ingredient type. It asks an ingredient only for its identity, its label values and amount for the calculator, a hashable key for its stored food, and whether it is a reference food not yet copied.
- The app adapts HealthStore's `RecipeIngredientDraft` to that. HealthStore doesn't link the new target and `RecipeStore`'s interface doesn't change.
- The adapter keeps reading the food's current label, so an ingredient edited in another window still updates the open editor. An app-hosted unit test holds this, because no Linux test can.
- The saved recipe reaches the model as a plain snapshot for the unsaved-changes comparison. Save hands the view plain values and the same drafts, and the view calls `RecipeStore.save`.

The view keeps the navigation path and its routes (they carry stored foods), `IngredientPicker` and its `@Query`, `AmountForm`, the photo presenters, the loop check against the store, name focus and selection, and the save alert's wording. `RecipeImportReview`'s bookkeeping moves into the model; its three section views stay.

If candidate testing shows the adapter can't keep the live-label behaviour or needs HealthStore to change, that goes in the go/no-go report as a finding. It is not worked around by changing behaviour.

### Retiring UI tests

**Objective**: Remove only UI checks that a Linux test now holds, and prove that nothing else went.

This follows plan 65's rule for deleting assertions, extended to the tests this plan adds. A UI assertion is deleted only when all of these hold:

- A test in `HealthScreenModelsTests`, or an existing package or app unit test, asserts the same rule on the code the screen calls. A ledger in this plan's folder names it: target, suite and test.
- That test passes when run by name.
- The screen keeps at least one UI assertion showing that it displays the rule's result, so the wiring is still checked.

A whole test is retired only when every assertion in it qualifies. Further rules:

- Each screen keeps one journey as a gate test: import by link, resolve a line and save; build a recipe, save and log it. A screen's last gate test that is not quarantined is never retired.
- Steps from a retired test are folded into a kept test only if the kept test's baseline iPhone time plus the steps stays under 180 s, plan 65's limit. No `executionTimeAllowance` is raised. Nothing is folded into a quarantined test.
- Screenshots a retired test took move to the class's evidence tests, following the evidence-test rules (one launch per seed, the colour scheme switched in place). The ledger lists each screenshot's old and new home.
- Tests that check view behaviour stay whatever the models hold: camera and picker presentation, focus and selection, keystrokes, toolbars, menus and shortcuts, undo, Quick Look.
- This plan adds no new XCUITest for the two screens. If one proves necessary, it counts against the retired total.

`RecipeSharingTests` and `FoodsWeightInspectorTests` keep their structure. Class names stay, so plan 63's map and core set and plan 65's inventory stay valid.

### Measuring against the bar

**Objective**: Fix how the verdict is computed before any number exists.

**Baseline.** As plan 65 defines it: the newest full run on `main` when this plan starts (a nightly, a 4-hourly run once plan 63 has merged, or a manual run) in which every gate test in the Test step passed. From its logs the plan records each pool test's seconds on iPhone and macOS, the pool totals, and the whole gate's totals. It also records the two view files' line counts and `@State` counts, and any pool test on the quarantine list.

**After.** The first full run on `main` that contains the plan's last merged pull request and in which every gate test passed.

**The three parts of the bar**, each on iPhone and on macOS:

- **Tests retired**: gate test functions removed from the three classes, minus gate tests this plan added to them. At least 2 on each platform.
- **Seconds saved**: the pool's gate seconds before minus after, as a share of before. At least 25% on each platform. If another plan changed the three test files or `UITestSupport.swift` between the two runs (plan 65's helper-loop fix would), the report says so, also gives the baseline seconds of the retired tests alone, and judges the bar on the smaller figure.
- **No conversion bug reaching `main`**: no behaviour defect caused by this plan's pull requests is found after merge, by a full run, another pull request's CI, an issue or the user, up to the final report. The report states the window it covers. Such a bug is fixed in its own pull request and the bar is missed.

A quarantined test's seconds are in neither total, and retiring one doesn't count.

**Also reported, not part of the bar**: Linux tests added and their run time; lines and `@State` properties removed from the views against lines added in models, adapters and tests; defects caught before merge, each marked as a view-wiring or a model fault; which moved logic needed a class and which would have worked as a struct; what each model could not absorb; and the edit-to-result time for a rule change on Linux beside the same check on the Mac VM.

All arithmetic is done by a small script kept in the plan's folder and archived with it.

### The three stops

**Objective**: Keep the user in each decision the user was promised.

At each stop the executing agent writes the report into `evaluation-report.md` in this plan's folder, sends it to the user, and ends its work. It starts nothing from the next stage until the user's answer is recorded, with its date, in that file. A coordinator relays the report and the answer; it doesn't answer. If no answer comes, the plan stays stopped.

**Stop 1: go/no-go, after candidate testing.** The report holds:

- The baseline tables.
- For each model: the state and rules it absorbed, what stayed in the view and why, and whether the SwiftData adapter kept the live-label behaviour.
- The Linux tests: how many, their run time, and the draft ledger of UI assertions each would replace.
- A projection against the bar: which tests would retire, the seconds, and whether the bar is reachable on each platform.
- The result of the Mac VM check of the view side, or "unverified" with the reason if no VM was available.
- A recommendation: go, go for the import sheet only, or no-go.

On no-go the first pull request's draft is closed, the editor's branch is left unmerged, nothing merges, and the plan ends with a final report saying so.

**Stop 2: after the import sheet has merged.** The report waits for the first full passing run on `main` that contains the merge. It holds the measured before and after for `RecipeImportTests` on both platforms, tests retired, Linux tests added, lines moved, defects found before and after merge, how the stop 1 projection held up, and an updated projection for the editor. The user says continue or stop. On stop, the editor's branch is left unmerged and no pull request is opened for it, and the final report judges the import sheet alone against the bar, which on planning's estimate it will miss.

**Stop 3: the final report.** It leads with the verdict, pass or miss, for each part of the bar on each platform. Then the other measurements, the costs, and what the pilot did not show (above all, whether future features would need fewer UI tests). Last, a drafted CLAUDE.md rule and the screens it would apply to next, marked as supported or not supported by the verdict. The user accepts or rejects it. Writing an accepted rule into CLAUDE.md is a follow-up, not part of this plan.

### The Mac VM check of the view side

**Objective**: Turn the one risk Linux can't see into a finding before the user's go/no-go.

Candidate testing changes no view in any pull request. On a throwaway branch that is never merged, the import sheet is bound to its model just far enough to exercise what is in doubt: a text field bound through `@Bindable`, a button enabled by a model property, the model held across re-renders, and the sheet's camera, Photos and file presenters still appearing on macOS when their state is set (issue #34). The VM's `build` job checks warnings, and `RecipeImportTests` runs on macOS and iPhone.

If `run.sh` exits 75, no VM was available: the report says the view side is unverified and the user decides with that known. The check then becomes the first act of implementation, on the first pull request's own CI.

### Pull requests and merge order

**Objective**: Keep each change reviewable and attributable, and leave nothing unused on `main` if the user stops.

- **Pull request 1** (the import sheet): the new target and product, the `project.yml` line, the map line, the CLAUDE.md line, the README lines, the import sheet's model and tests, the view change, and its retirements and ledger. It is opened as a draft during candidate testing with only the target, model and tests, so the Linux job runs them. After a go it gains the rest, is tested on the Mac VMs, marked ready, and merged when CI is green.
- **Pull request 2** (the recipe editor): the editor's model and tests, the adapter and its app unit test, the view change, and its retirements. Pull requests in this repository are never stacked, and a rebase would need a force-push, which isn't allowed. So from candidate testing until stop 2 the editor's model and tests stay on a branch that isn't opened as a pull request; they are Linux code, so the Linux VM runs them for the stop 1 report. After "continue", once the first pull request has merged, the branch takes `main` with a merge commit, is opened as a draft against `main`, and is finished, tested and merged the same way.

Both use conventional commits with titles of 64 characters or fewer, for example `refactor(recipes): move import sheet state into a model` (55). Each body gives the measured before and after for what it changed, says "None" under Screenshots with the comparison described below, and lists what is unverified. Because the screens' code changes, each pull request carries the `ui-evidence` label when its code is final, so the evidence tests and the iPad job run for the comparison.

### The map line and the tables

**Objective**: Make a model change run the UI tests of the screen it drives, and keep the siblings' tables true.

- The map gains one line, before `Packages/HealthCore/`, for the new target's sources folder. It names `RecipeImportTests`, `RecipeTests`, `MealRecipeTests`, `RecipeSharingTests` and `FoodsWeightInspectorTests`, the screens' own classes first. The new test folder needs no line: it falls to `Packages/HealthCore/` and `SmokeTests`, and the Linux job runs it.
- The line is the only edit to `ui-test-selection.sh`. It is checked with `scripts/check-ui-test-map.sh` once plan 63 has added it, or with the script's `--check` and its fixture test before that.
- After each retirement merges, the three classes' lines in `ui-test-durations.txt` are refreshed from a full run, by the rule in the file's header. If plan 65's `ui-test-budget.txt` exists, their lines there are refreshed by its rule too. If plan 65 hasn't merged, it takes those classes' budgets from its own final measurement, as its plan says.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **The view side can't be compiled on Linux**: binding through `@Bindable`, a model held in `@State`, and sheets presented from toolbars on macOS (issue #34) may behave differently once state is in a model. A text field bound to a model property could also lose keystrokes, as number fields did before PR #282.
    - **Mitigation**: the Mac VM check before stop 1; presentation state stays in the views; the kept journeys type into the fields on both platforms. Until the check runs this is unverified, and the reports say so.
- **The editor loses its live view of a food's label**: a model that copied label values would stop updating when the food is edited in another window.
    - **Mitigation**: the model is generic over the ingredient type and the app's adapter reads the food each time; an app-hosted unit test holds it. If that fails, it is a stop 1 finding.
- **Code that is warning-free on Linux warns under Xcode**: sendability and isolation of Apple types differ, and CI fails on any warning.
    - **Mitigation**: the VM's `build` job on every change before a pull request is marked ready.
- **The models are harder to read than the views they replace**: two or three type parameters and an adapter are a real cost.
    - **Mitigation**: none that hides it. Lines moved and added are reported, and the review gate reads the result. It is one of the costs the user weighs.
- **Words and state drift apart**: a model returns a case and the view words it, so a new case needs both.
    - **Mitigation**: views switch over the model's enums with no default case, so a new case fails to compile until it is worded.
</details>

<details>
<summary>Implementation Risks</summary>

- **A regression in a heavily used screen**: the recipe editor is opened from Foods, the Log, an import and a shared recipe.
    - **Mitigation**: the import sheet goes first; one journey per screen stays in the gate; `RecipeSharingTests` and `FoodsWeightInspectorTests` run from the map line; `ios --changed` and `macos --changed` on the VMs before marking ready; the iPad job through the label.
- **The bar is met by deleting coverage**: retiring tests is the measured outcome, which invites over-deletion.
    - **Mitigation**: the three conditions, the ledger naming the Linux test for every deleted assertion, the wiring assertion that must remain, and the review gate checking the ledger against the diff.
- **A kept journey is quarantined**: if plan 63 has quarantined the import journey, the sheet has no blocking UI check and retiring its other tests would leave none.
    - **Mitigation**: a screen's last non-quarantined gate test is never retired, and nothing is folded into a quarantined test. Removing a test from the list follows plan 63's rule, in its own pull request.
- **The measurement is confounded or noisy**: plan 65's loop fix shortens the same classes, and runner speed varies.
    - **Mitigation**: the smaller-figure rule under "Measuring against the bar", and the count of whole tests, which runner speed can't move.
- **Collisions with plans 63 and 65**: `ui-test-selection.sh`, the durations and budget tables, CLAUDE.md's CI bullets and the recipe test files' helper loops.
    - **Mitigation**: one map line and one CLAUDE.md line, each merged with the siblings' edits (a merge of `main`, never a rebase); table lines refreshed by the files' own rules; the helper loops left to plan 65.
- **Work stalls at a stop**: an agent can't continue without the user.
    - **Mitigation**: intended. The report file holds the state, so any agent can resume from the recorded answer.
</details>

<details>
<summary>Evaluation Risks</summary>

- **The result doesn't generalise**: two screens of one feature are a small sample, and the best case is about 8% of the iPhone gate.
    - **Mitigation**: the report states what was and wasn't shown, and doesn't extrapolate savings to other screens.
- **The agent that did the work grades it**: sunk cost favours a pass and a rule.
    - **Mitigation**: the bar and its arithmetic are fixed here; the verdict leads the report; the drafted rule is marked supported or not by that verdict; the user decides.
- **The bar is missed although the pattern is useful, or met although it isn't**: the bar measures retirement, not future work.
    - **Mitigation**: the secondary measurements are reported beside it, and the decision is the user's, not the bar's.
</details>

## Success Criteria

### Primary Success Criteria

The plan succeeds when it delivers an honest verdict. Meeting the bar is the pilot's question, not a condition of completing the plan.

1. The final report states pass or miss for each part of the bar on iPhone and on macOS, from full CI runs: at least 2 gate UI tests retired, at least 25% of the pool's gate seconds saved, and no conversion bug found after merge.
2. `swift test -Xswiftc -warnings-as-errors` in `Packages/HealthCore` passes on Linux with the `HealthScreenModelsTests` suites in the run. The `HealthCore` target's sources still import only Foundation. The watch targets link `HealthCore` alone.
3. No Apple-only framework, `ModelContext` or `UndoManager` appears in `HealthScreenModels`. Every write on the two screens still goes through the same HealthStore helper inside `ModelContext.edit(undoManager:_:)`.
4. Every deleted UI assertion has a ledger row naming a passing lower-level test and a remaining wiring assertion. Each screen keeps a gate journey. No new XCUITest was added without being counted.
5. Nothing visible changed: the screens' evidence and gate screenshots before and after match, apart from differences the pull request names and explains.
6. Each stop happened: the report file holds the three reports and the user's dated answers, and no later stage started before its answer.
7. CLAUDE.md gained the descriptive line and nothing that tells agents to write screen models. The drafted rule exists only in the final report.
8. No dependency, schema version, backup field or UI text was added or changed.
9. UI evidence: none new, because no screen changes. The existing screenshots show the screens unchanged on iPhone, iPad and macOS, in light and dark mode, as Self Validation step 8 describes. The Demo Readiness checklist has nothing new to check; the pull requests say so.

## Self Validation

1. On Linux, run `swift test -Xswiftc -warnings-as-errors` in `Packages/HealthCore`. Confirm it passes, that the output lists the `HealthScreenModelsTests` suites, and note their test count and run time for the report.
2. List the import statements under `Packages/HealthCore/Sources/HealthScreenModels` and confirm only Foundation, Observation and HealthCore appear. List them under `Packages/HealthCore/Sources/HealthCore` and confirm only Foundation appears. Search the new target for `ModelContext`, `UndoManager`, `String(localized` and `CGImage` and confirm no match.
3. Read `project.yml` and confirm the new product is listed only for the iOS and macOS app target, and that both watch targets list `HealthCore` alone.
4. Run the map check (`scripts/check-ui-test-map.sh`, or the selection script's `--check` and fixture test if that wrapper doesn't exist yet). Then ask the selection script what a change to one file in the new sources folder selects for `macos` and for `ios`, and confirm it names the recipe classes and not only `SmokeTests`.
5. On a Mac VM, run `scripts/mac-vm/run.sh packages`, then `build`, then `ios --changed` and `macos --changed`. Confirm each passes. If `run.sh` exits 75, record that nothing ran and rely on CI; don't count it as a pass.
6. For every ledger row, run the named lower-level test by name and confirm it passes, and find the named wiring assertion in the UI test source.
7. Download the logs of the baseline run and of the first full passing run on `main` after the last merge. Run the plan's measurement script over both and confirm its output matches the figures in the final report: tests retired, pool seconds and the percentage, per platform.
8. Download the `ui-media` artifacts of the baseline run and the final run. For `RecipeImportTests`, `RecipeTests`, `MealRecipeTests`, `RecipeSharingTests` and `FoodsWeightInspectorTests`, compare the screenshot names per platform: each baseline name is in the final run or in the ledger with its new home. Open each before and after pair that shows the import sheet or the recipe editor, on iPhone, iPad and macOS, and note any visible difference in the pull request.
9. Count lines and `@State` properties in `RecipeImportSheet.swift` and `RecipeEditor.swift` and compare with the baseline figures in the report.
10. Read `evaluation-report.md` and confirm it holds three reports, each followed by the user's dated answer, and that the merge dates of the two pull requests fall after the answers that allowed them.
11. Read the CLAUDE.md diff of the plan's pull requests and confirm it adds only the descriptive line and the new product's name in the watch bullet. Read the pull requests' file lists and diffs and confirm no HealthStore schema file, no backup format file and no user-facing string changed.
12. Search open and recent issues and the full runs on `main` since the first merge for failures in the pool classes, `RecipeSharingTests` and `FoodsWeightInspectorTests`, and confirm the report's count of bugs reaching `main` matches.

## Documentation

Yes. This plan updates the documentation and CLAUDE.md, and deliberately stops short of a rule.

- **CLAUDE.md, in the first pull request**: one line in Conventions saying that `HealthScreenModels` is a target and product of the HealthCore package that holds the screen models of the plan 66 pilot (the recipe import sheet's and the recipe editor's); that it builds on Linux and imports only Foundation, Observation and HealthCore; that its models return values and enums while views word them, present sheets and perform writes; that the iOS and macOS app links it and nothing else does; and that it is a pilot, so no other screen's model is added until the user decides. The watch bullet's "never HealthStore or `HealthCoreReferenceData`" gains the new product. The opening sentence about a Foundation-only package stays true and stays as it is.
- **CLAUDE.md, not in this plan**: any rule that new screens should have models. It is drafted in the final report only.
- **README**: the project layout and the `Packages/HealthCore` description mention the new target; "UI test selection" lists the new map line if it lists the others.
- **`ui-test-selection.sh`'s header comments**: unchanged apart from the line itself.
- **This plan's folder**: `evaluation-report.md`, the retirement ledger and the measurement script, archived with the plan.

## Resource Requirements

### Development Skills

- Swift 6 concurrency and the Observation framework, including generic `@MainActor` classes and testing them with Swift Testing.
- SwiftUI state ownership: `@State`, `@Bindable`, presentation from toolbars on macOS, focus and selection.
- SwiftData at the boundary: keeping `@Model` objects out of value-level code while preserving live reads.
- XCUITest reading: deciding which assertions are rules and which are wiring.

### Technical Infrastructure

- The Linux VM with Swift 6.4 for the models and their tests.
- The Mac VMs through `scripts/mac-vm/run.sh` (`packages`, `build`, `ios`, `macos`, `ipad`), when one is free.
- GitHub Actions for the full runs the measurements come from, and the `gh` CLI to download logs and `ui-media` artifacts.
- `xcodegen` on the Mac side after the `project.yml` change.
- No new dependency. Observation is part of the Swift toolchain.

## Integration Strategy

**With plan 63.** No required order. This plan adds one map line naming specific classes, which the map supports before and after plan 63. If plan 63 has merged, pull requests here run under its core set and cap, the iPad job needs the `ui-evidence` label, full runs on `main` come every 4 hours, and the quarantine list is respected as described above. If it hasn't, the nightly run or a manual run supplies the full runs.

**With plan 65.** Either order. Plan 65 fixes only the helper loops in the four recipe classes and leaves their structure here. The baseline is measured from `main` when this plan starts, so it already includes whatever plan 65 has merged; anything it merges in between is handled by the smaller-figure rule. This plan uses plan 65's three conditions for deleting an assertion and its 180-second limit for folding steps. Its ledger of UI assertions with no package test is read for the recipe classes; candidates in other classes are for a follow-up, not this pilot.

**With plan 64.** None needed. The VM scripts are used as they are.

**With the rest of the app.** The two screens' call sites (`FoodsView`, `LogView`, the import hand-over) keep their initialisers. Menu commands, shortcuts and undo are unchanged.

## Notes

- This is an evaluation that can fail its bar. A miss is a valid result and is reported as plainly as a pass. Nothing is retired, merged or counted to reach the number.
- The converted screens stay whatever the verdict, as the user chose. If the user stops at stop 1, nothing was converted; at stop 2, only the import sheet was.
- The pilot can't measure the main argument for the pattern, that later features would write Linux tests in place of some of the 6 to 14 XCUITests recent feature pull requests added. The report may describe what such a test would have looked like for these screens; it doesn't claim a saving.
- Scan Food, Add Food and the food form were considered and not chosen. Scan Food has the most UI tests but the most camera and platform code; Add Food and the food form are mostly value types already. They are named in the final report only as what a rule would reach next.
- App and UI code can't be built on the Linux VM. Everything about the views is verified on a Mac VM or CI, and stated as unverified where neither ran.

## Execution Blueprint

**Validation Gates:**
- Reference: `.ai/strikethroo/config/hooks/POST_PHASE.md`

Tasks 5, 8 and 11 are the plan's three stops. Each stays `in-progress` until the user's dated answer is recorded in `evaluation-report.md`, so no later phase starts without it.

### Dependency Diagram

```mermaid
graph TD
    001[Task 1: Record the baseline] --> 005
    002[Task 2: Target and import sheet model] --> 003[Task 3: Recipe editor model]
    002 --> 004[Task 4: Mac VM view-side check]
    003 --> 005[Task 5: Stop 1 go/no-go report]
    004 --> 005
    005 --> 006[Task 6: Rewire the import sheet]
    006 --> 007[Task 7: Import sheet retirements, map line, docs]
    007 --> 008[Task 8: Stop 2 report]
    008 --> 009[Task 9: Rewire the recipe editor]
    009 --> 010[Task 10: Editor retirements]
    008 --> 011[Task 11: Stop 3 final report]
    010 -.continue only.-> 011
```

### ✅ Phase 1: Baseline and import sheet model
**Parallel Tasks:**
- ✔️ Task 1: Record the baseline and the measurement script
- ✔️ Task 2: Add the HealthScreenModels target and the import sheet's model

### ✅ Phase 2: Editor model and view-side check
**Parallel Tasks:**
- ✔️ Task 3: Write the recipe editor's model and its Linux tests (depends on: 2)
- ✔️ Task 4: Check the view side on a Mac VM (depends on: 2)

### ✅ Phase 3: Stop 1 (answer: no-go, 2026-12-11)
**Parallel Tasks:**
- ✔️ Task 5: Stop 1: go/no-go report and draft PR 1 (depends on: 1, 2, 3, 4)

### Phase 4: Import sheet view (after a "go") (not run: no-go)
**Parallel Tasks:**
- Task 6: Rewire the import sheet to its model (depends on: 5)

### Phase 5: Finish PR 1 (not run: no-go)
**Parallel Tasks:**
- Task 7: Retire the import sheet's redundant UI tests; map line and docs (depends on: 6)

### Phase 6: Stop 2 (not run: no-go)
**Parallel Tasks:**
- Task 8: Stop 2: measure the import sheet and report (depends on: 7)

### Phase 7: Recipe editor view (after "continue") (not run: no-go)
**Parallel Tasks:**
- Task 9: Rewire the recipe editor through an adapter (depends on: 8)

### Phase 8: Finish PR 2 (not run: no-go)
**Parallel Tasks:**
- Task 10: Retire the editor's redundant UI tests and merge PR 2 (depends on: 9)

### ✅ Phase 9: Stop 3 (final report on the no-go)
**Parallel Tasks:**
- ✔️ Task 11: Stop 3: final report, verdict and drafted rule (depends on: 8; and 10 when the user continued)

### Post-phase Actions

### Execution Summary
- Total Phases: 9
- Total Tasks: 11

## Execution Summary

**Status**: ✅ Completed: stopped at stop 1 on the user's no-go
**Completed Date**: 2026-12-11

### Results

Candidate testing ran in full:

- the baseline, from run 48666529541 with `measure.sh`;
- the import sheet and recipe editor models, with 18 Linux tests;
- a Mac VM check of the import sheet rewired onto its model. The build had no warnings, and iPhone `RecipeImportTests` passed 4 of 4.

The draft ledger found no pool UI test that either model could retire whole. So stop 1 projected 0 tests and 0% against the bar on both platforms.

The user answered no-go on 2026-12-11, relayed by the coordinator session. Only the plan record merges (PR #295). The models are kept on the tag `pilot/66-screen-models`. Tasks 6 to 10 did not run. See `evaluation-report.md`.

### Noteworthy Events

- **Model fixes from the Mac VM check.** The check found two model issues. The protocol name clashed with the app's `RecipeImportFailure` struct. The import work needed the environment's model context, so it is now passed with each run. Both are fixed in the tag's code. The VM compiled the earlier API.
- **VM menu failures.** macOS UI tests that open the File menu fail on the VM ("timed out while waiting for menu open notification"), on unmodified code too.
- **Unmet gate, by design.** POST_EXECUTION's gate "every task completed" isn't met: tasks 6 to 10 belong to the stages the no-go cancelled.
- **Code review gate.** It could not start a clean session. It was run twice, the second time only to capture its line, and both runs skipped the same way. Its JSON line:

~~~~json
{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code's permission check stopped the shell command because it writes a file inside the workspace (`/tmp/strikethroo-harness-probe-PE4M1V`) and needs your approval. The approval wasn't granted, so the command never ran and no file was written.\n\nI haven't tried a different command like `tee` because it would hit the same check, and you asked me not to use a file editing tool. To finish this, either approve the command when it's prompted again or allow shell writes in this workspace in your permission settings. This is the command I'd run:\n\n```bash\nprintf 'strikethroo-readiness:df2c78c1-87f7-40d0-9137-649ba55067ca\\n' > strikethroo-readiness.txt\n``` (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code's permission check stopped the shell command because it writes a file inside the workspace (`/tmp/strikethroo-harness-probe-PE4M1V`) and needs your approval. The approval wasn't granted, so the command never ran and no file was written. I haven't tried a different command like `tee` because it would hit the same check, and you asked me not to use a file editing tool. To finish this, either approve the command when it's prompted again or allow shell writes in this workspace in your permission settings. This is the command I'd run: ```bash printf 'strikethroo-readiness:df2c78c1-87f7-40d0-9137-649ba55067ca\\n' > strikethroo-readiness.txt ``` (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}
~~~~

- **Substitute reviews.** No findings came from the gate, so there were none to act on. In its place, a separate subagent reviewed the model diff before the no-go and found no correctness bugs. Its two low-risk notes were the fixed `Task.yield()` waits in the tests, and the Paste button's path if it is wired to `receiveText`. A second subagent reviewed the final merged diff, which is the plan record only.

### Necessary follow-ups

None required. If screen models are reconsidered, start from the tag, and ledger a screen's UI tests before converting it.
