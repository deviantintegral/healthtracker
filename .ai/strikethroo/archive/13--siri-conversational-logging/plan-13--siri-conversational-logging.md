---
id: 13
summary: "Conversational logging and questions through the new Siri (iOS 27 and macOS 27): App Intents and App Entities for logging food and weight, editing and deleting entries, and answering questions about today and trends, with Foods and entries in the on-device Spotlight semantic index"
created: 2026-12-04
---

# Plan: Siri Conversational Logging

## Original Work Order

> Support conversational logging and interaction with the app using the new Siri AI functionality.

## Plan Clarifications

| Question | Answer |
| --- | --- |
| Which Siri interactions are in scope? | User: all four. Log food by voice, log weight by voice, ask about today and trends, and edit or delete entries, including entries on screen. |
| What happens when a spoken food matches none of the user's Foods? | User: Siri says it couldn't find that food and offers to open Add Food with the name filled in. Nothing is estimated or invented, which follows CLAUDE.md's "Never auto-save AI output" rule. |
| Does Siri confirm before it writes? | User: only when unsure. An exact, single match is logged straight away. Several matches lead to Siri asking "X or Y?" Deletes always confirm. |
| Which platforms? | User: iOS and macOS. One set of intents is built for both, and the Mac gets whatever Siri, Spotlight and Shortcuts support macOS 27 gives App Intents. |
| What goes into the Spotlight semantic index? | User: Foods and logged food entries. Weights, goals and totals are answered by intent queries and are not indexed. Indexing is on-device. |
| Is backwards compatibility required? | User: no work beyond the usual rules. No schema or backup change is planned. If one turns out to be needed, it follows CLAUDE.md: a new additive `VersionedSchema` and an extended backup. |
| Approved scope summary | User: approved as summarized. That summary also excluded custom Siri snippet views and matching against plan 11's reference foods. |
| Can one request log several foods ("two eggs and a slice of toast for breakfast")? (refinement) | User: yes. Each item is matched on its own, and Siri asks only about the unsure ones. All items go into the same meal in one save. |
| Do questions work while the device is locked? (refinement) | User: no. Every intent, questions included, requires an unlocked device. |
| How does the Mac menu-command rule apply? (refinement) | User: as a recorded exception. Siri and Shortcuts are system entry points with no menu commands. Every action they reach already has one in the app, and the prefilled Add Food form keeps its existing command. |
| What if a spoken amount fits none of the Food's servings (for example "two slices" with no slice serving)? (refinement) | Auto-resolved from the confirm-when-unsure answer: that counts as unsure. Siri asks which of the Food's servings, or what amount, it meant, and never logs a guessed amount. |
| Do Siri writes join the app's undo stack? (refinement) | Auto-resolved from `ModelUndo.swift`: no. Without a window undo manager, `ModelContext.edit(undoManager: nil)` saves without undo. Corrections go through Siri ("change that") or the app's forms. |
| What states and devices does the prefilled Add Food screenshot need? (refinement) | Auto-resolved from `POST_EXECUTION.md` and the plan 06–11 practice: iPhone, iPad and Mac, in light and dark mode, with a realistic name ("Banana bread") and a long name that must not truncate badly. |

## Research Findings (2026-12-04)

These come from Apple's WWDC26 sessions 240 ("Build intelligent Siri experiences with App Schemas"), 343, 344 ("Code-along: Make your app available to Siri"), 345 and 347 ("Secure your app: mitigate risks to agentic features"), and from the WWDC26 iOS guide. The task that builds the package confirms exact API names in Xcode.

- **The new Siri reaches apps only through App Intents.** An intent that adopts an App Schema "becomes available as a tool to the Siri model". SiriKit is deprecated.
- **No App Schema domain fits nutrition, health or weight.** The domains shown were messages, mail, calendar, photos, audio, clock, maps and system (`system.open`, `system.searchInApp`). The schema domain documentation page didn't load, so the task that builds the package confirms the full list in Xcode. If a fitting domain exists, the intents adopt it. Otherwise they are custom `AppIntent`s with `AppShortcutsProvider` phrases and parameter summaries, plus entities Siri can search.
- **Entities**: `AppEntity` with an `EntityQuery`, `EntityStringQuery` (`entities(matching:)`) for name lookups, `IndexedEntity` with `@Property(indexingKey:)` for the semantic index, and donations through `CSSearchableIndex.indexAppEntities` / `deleteAppEntities` from every create, update and delete path. `IndexedEntityQuery` supports reindexing.
- **On-screen awareness**: `.appEntityIdentifier(EntityIdentifier(for:identifier:))` on list rows, or `.userActivity` for one primary item. The annotation API exists for SwiftUI, UIKit and AppKit.
- **Conversation**: Siri itself handles multi-turn follow-ups ("actually make it two"), disambiguation and the confirmation of destructive intents. Apps supply `requestDisambiguation`, `requestConfirmation` and dialog text. Update intents use `IntentParameter.valueState` to tell "set", "cleared" and "not mentioned" apart.
- **Privacy and security**: entities are private by default (`OwnershipProvidingEntity`), so Siri may skip confirmations for them. `authenticationPolicy` can require an unlocked device. Schema defaults can only be made stricter.
- **Execution**: intents can run in the app process or in an App Intents extension. `allowedExecutionTargets` chooses where.
- **Testing**: the new `AppIntentsTesting` framework runs intents in isolation, with no Siri and no UI. Apple recommends testing in this order: AppIntentsTesting, Shortcuts, Spotlight, then Siri end to end.
- **No entitlement or paid developer account** is named for App Intents or Spotlight indexing.
- **Unconfirmed**: how far conversational Siri works on macOS 27, and whether Siri always prefers app data over a general answer for custom intents. The sessions show only iOS.

## Executive Summary

HealthTracker can only be used by opening it and tapping through forms. This plan lets the user talk to it through iOS 27's new Siri, and through whatever Siri and Shortcuts support macOS 27 gives App Intents. Examples: "Log a medium apple for lunch", "Log two eggs and a slice of toast for breakfast", "Log my weight, 82.4 kilograms", "How many calories do I have left?", "What did I have for breakfast yesterday?", "Change that to two servings" and "Delete the last thing I logged". Siri uses the app's own data, matched against the user's Foods and their serving sizes. When it isn't sure, it asks rather than guessing. When a food can't be found, it offers to open Add Food with the name filled in. It never makes up nutrition values.

The work is a new Apple-only package, `HealthIntents`, holding the App Intents, App Entities, queries and Spotlight indexing, with no UI frameworks. It follows the project's split. Matching a spoken phrase to Foods and servings, choosing the meal and day, and wording the answers are rules in HealthCore, tested on Linux. Every write goes through the existing HealthStore helpers, so Health sync versions, tombstones, snapshots and the per-day rules stay correct. The app registers the shared model container with the intents and adds on-screen annotations to Log and Today, so "that" and "the second one" refer to what the user sees.

Foods and logged entries are donated to the on-device Spotlight semantic index, so Siri can find "the granola I had Tuesday". Weights, goals and totals are answered by queries at the time of asking. No schema change, server, network call or new dependency is needed.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| No App Intents. Siri and Shortcuts can't reach the app. | A `HealthIntents` package with intents for logging food and weight, editing and deleting entries, and answering questions | The new Siri reaches apps only through App Intents |
| Foods and entries are invisible to Siri and Spotlight | `FoodEntity` and `FoodEntryEntity` are `IndexedEntity`s, donated from every create, update and delete path, plus a `WeightEntryEntity` that isn't indexed | Siri resolves "the granola" and "what I had Tuesday" semantically |
| Food search is plain text matching in `Food.matching` | HealthCore `SpokenFoodMatcher` ranks the user's Foods and serving sizes against a spoken phrase and reports one match, several, or none | A deterministic, Linux-tested rule decides when Siri may log straight away |
| Day and meal defaults live in forms (`MealType.default(forHour:)`) | HealthCore `SpokenLogTarget` picks the day, meal and timestamp from what was said, with the same defaults as the forms | Voice and forms log to the same place |
| Today and Trends answers exist only as views | HealthCore `SiriAnswers` words answers from `DaySummary`, `RemainingCalories` and `TrendReport` | Spoken answers match what the app shows and are tested |
| Log and Today rows have no entity identity | Rows carry `.appEntityIdentifier` annotations | "Delete that" and "change the second one" act on what is on screen |

### Background

- **Data model** (`SchemaV5`): `Food` has serving sizes, a label basis and nutrients. `Meal` has a timestamp, time zone and `MealType` (breakfast, lunch, dinner, snack). `FoodEntry` snapshots the Food with an `EntryAmount` (`.servings(count, servingName:)`, `.grams`, `.milliliters`). `WeightEntry` stores kilograms and has an `origin` (app or Health). `CalorieGoal` is per day.
- **Write helpers that must be used**: `FoodEntry.setAmount` and `HealthRecords.delete` (versions and tombstones), `WeightEntry.update`, and `Meal.setTimestamp`. Health-origin weights are read-only, so Siri can't edit or delete them either. Re-logging goes only through `FoodEntry.relog` and the helpers built on it.
- **Undo**: `ModelContext.edit(undoManager:_:)` saves and, given an undo manager, records undo. Siri writes have no window undo manager, so they call it with `nil` (a save without undo). The user corrects them through Siri ("change that", "delete that") or in the app.
- **Health sync**: `HealthSyncCoordinator` already schedules a sync after any save that touches synced models. Intents run in the app process (see below), so Siri writes reach Apple Health with no extra wiring.
- **Units**: the user's mass unit setting (`HealthTracker/Shared/Units.swift`) decides how weights are spoken back. Siri passes weights as `Measurement<UnitMass>`, so any spoken unit is accepted.
- **Rules carried over**: no network calls, no server, no new third-party dependency (App Intents and Core Spotlight are system frameworks), no paid developer account, and nothing can be built for Apple platforms in the Linux VM.
- Plans 10 (recipes) and 11 (reference foods) are not merged. This plan matches only the user's own `Food`s. Once recipes or reference foods land, extending the matcher is a separate change.

## Architectural Approach

```mermaid
graph LR
  Siri[Siri / Shortcuts / Spotlight] --> Intents
  subgraph HealthIntents["Packages/HealthIntents (AppIntents, CoreSpotlight; no UI frameworks)"]
    Intents[LogFood, LogWeight, ChangeEntry, DeleteEntry, Ask* intents]
    Entities[FoodEntity, FoodEntryEntity, WeightEntryEntity + queries]
    Index[SpotlightIndexer]
    Shortcuts[AppShortcutsProvider]
  end
  subgraph HealthCore["HealthCore (Linux-tested)"]
    Matcher[SpokenFoodMatcher]
    Target[SpokenLogTarget]
    Answers[SiriAnswers]
  end
  subgraph HealthStore["HealthStore (SwiftData)"]
    Helpers[relog / setAmount / HealthRecords.delete / WeightEntry.update / DaySummary / TrendLoader]
  end
  subgraph App["HealthTracker app"]
    Reg[Registers ModelContainer + index hooks]
    Annot[Log + Today row annotations]
    Open[Open Add Food prefilled]
  end
  Intents --> Matcher & Target & Answers
  Intents --> Helpers
  Entities --> Helpers
  Helpers -. after save .-> Index
  Reg --> Intents
  Intents -- no match --> Open
```

### HealthCore Rules

**Objective**: Keep every decision Siri relies on deterministic and tested on Linux.

- **`SpokenFoodMatcher`**: matches each item of a request separately. A request may name several foods (Plan Clarifications). For each item, given a spoken food phrase and an optional amount phrase ("a medium", "two slices", "150 grams", "half a cup"), plus the candidate Foods (ID, name, brand, serving names, favourite flag and last-used date), returns `.single(food, amount)`, `.needsAmount(food, servings)` when the food is certain but the amount fits none of its servings or its basis, `.several([candidates])` (best first, at most five) or `.none`. Matching normalises case, punctuation, plurals and leading articles. Exact name, or name plus brand, beats a prefix match, which beats a word match. Favourites and recency (the existing `RecentFoods` ranking) only break ties and never turn a weak match into `.single`. An amount maps to a named serving ("medium" → the "1 medium" serving), a count of the default serving, or grams or millilitres when the label basis allows (checked with `ServingScaler.canScale`). With no amount, the default is `AmountPrefill.initialAmount`, so voice and forms prefill alike.
- **`SpokenLogTarget`**: from an optional spoken meal and day ("for lunch", "yesterday"), the current time and time zone, picks the `LoggedDay`, the `MealType` (default `MealType.default(forHour:)`) and the timestamp. Entries join that day's existing meal of that type when there is one, following plan 06's `LogAgainRule` meal targeting. Otherwise a new meal is created.
- **`SiriAnswers`**: builds the spoken and displayed text for each question from plain values: calories left or over (`RemainingCalories`), a nutrient's total against its goal where one exists, a day's entries grouped by meal, the latest weight and its change over a range, and average calories over a range (from `TrendReport`). Numbers are rounded the way the app displays them, in the user's units. "No goal set" and "nothing logged" each have their own wording.
- Unit tests cover each rule's branches, including ties, plurals, an unknown serving, a basis that can't take grams, midnight boundaries and time zones.

### HealthIntents Package

**Objective**: Expose the app's data and actions to Siri, Shortcuts and Spotlight, on iOS and macOS, without UI frameworks.

- A new Swift package `Packages/HealthIntents` (Apple-only: AppIntents, CoreSpotlight, SwiftData through HealthStore). It is added to `project.yml` for both destinations and conforms to `AppIntentsPackage`, as does the app. Its `Package.swift` and test target follow `LabelScanning`'s layout so CI can run `swift test --package-path Packages/HealthIntents`.
- **Execution target**: intents run in the app process (`allowedExecutionTargets` = main). The CloudKit-configured container, the Health sync coordinator and the undo-free save path already live there, and an extension would need an App Group, which this project doesn't set up. The app registers its `ModelContainer` with `AppDependencyManager` at launch, and intents receive it through `@Dependency`. Intents that only read set `openAppWhenRun = false`.
- **Entities**:
  - `FoodEntity` (ID: the Food's persistent identifier, encoded): name, brand and serving names. It is an `IndexedEntity` with name and brand as indexed text. `EntityStringQuery` calls `SpokenFoodMatcher`.
  - `FoodEntryEntity`: food name, amount description, meal, day and calories. Indexed so Siri can find past entries. Its suggested entities are today's entries, newest first, so "the last thing I logged" resolves.
  - `WeightEntryEntity`: date, weight in the user's unit and origin. Not indexed, and reachable through queries only. Health-origin entries are listed but can't be edited or deleted.
- **Intents** (custom `AppIntent`s unless Xcode lists a fitting App Schema, see Research Findings):
  - `LogFoodIntent` (a list of food and amount items, plus an optional meal and day for the whole request). It calls `SpokenFoodMatcher` for each item. `.several` calls `requestDisambiguation`, and `.needsAmount` asks for the amount with the Food's servings as options. Only once every item is resolved does it log them all, through `FoodEntry.relog`'s snapshot path, into the one meal `SpokenLogTarget` picks, in a single save. If any item is `.none`, nothing is logged. Siri names the missing food ("I couldn't find *banana bread* in your foods") and offers to open the app, which opens Add Food with that name filled in. The others can be logged once it exists. It answers with what was logged and the new calories left.
  - `LogWeightIntent` (`Measurement<UnitMass>`, optional date). Creates an app-origin `WeightEntry` and answers in the user's unit. It's not in `HealthSync`, so it builds on macOS. On iOS the coordinator's save hook pushes it to Health.
  - `ChangeFoodEntryIntent` (`FoodEntryEntity`, new amount, and optionally a new meal or time) through `FoodEntry.setAmount` and `Meal.setTimestamp`, using `valueState` so an unmentioned field is left alone.
  - `ChangeWeightIntent` through `WeightEntry.update`. It refuses Health-origin weights with a spoken reason.
  - `DeleteFoodEntryIntent` and `DeleteWeightIntent` through `HealthRecords.delete`, always behind `requestConfirmation`. Deleting a Health-origin weight is refused.
  - `AskCaloriesLeftIntent`, `AskNutrientTotalIntent` (a `Nutrient` app enum), `AskDayLogIntent` (day, optional meal) and `AskTrendIntent` (weight or calories, over a week, a month or a custom range) load data through `DaySummary` and `TrendLoader` and answer through `SiriAnswers`.
- **`AppShortcutsProvider`**: phrases for log food, log weight, calories left and what I ate, so the intents also work in Shortcuts and Spotlight and before Siri has learned the app.
- **Spotlight indexing**: a `SpotlightIndexer` with `index(foods:)`, `index(entries:)`, `remove(ids:)` and `reindexAll(in:)`. The app calls it after saves (it observes `ModelContext.didSave`, as `HealthSyncCoordinator` does) and on launch when an index version number stored in `UserDefaults` changes. Removals use `deleteAppEntities`. Backup restore and Merge Foods are covered by the same save observer. Nothing leaves the device.
- **Security**: every intent, questions included, sets `authenticationPolicy` to require an unlocked device (Plan Clarifications), so health data is never read or written from the Lock Screen. Entities stay private (the default ownership).

### App Integration

**Objective**: Wire the intents into the running app and make on-screen items addressable.

- `HealthTrackerApp` registers the container dependency and starts the index observer.
- Log and Today rows for food entries get `.appEntityIdentifier`, and the Weight list rows do too, so on-screen requests resolve to them. This changes nothing visible.
- An "open Add Food with a name" route. `LogFoodIntent`'s no-match path opens the app on the Log section with the Add Food form presented and the name filled in, through the app's existing presentation state (it follows the `.observes(sheet == nil)` rule, issue #34). On the Mac it opens in the frontmost window, or a new one if none is open.
- No menu commands are added. This is a recorded exception to CLAUDE.md's Mac menu-command rule (Plan Clarifications): Siri and Shortcuts are system entry points, and every action they reach already has a menu command. The new UI is the prefilled Add Food form, which reuses the existing form and its shortcuts.

### Tests

**Objective**: Prove the rules, the intents and the wiring without relying on a live Siri, which CI doesn't have.

- HealthCore: Linux unit tests for `SpokenFoodMatcher`, `SpokenLogTarget` and `SiriAnswers`.
- HealthIntents: package tests with `AppIntentsTesting` (or by calling `perform()` directly if that framework can't run in a package test) against an in-memory HealthStore container. They cover each intent's single, several and none paths, every write going through its helper (a version bump and a tombstone on delete), refusal of Health-origin weights, confirmation on delete, and indexer calls on create, update and delete. These run on CI's macOS job.
- UI test: launching with a test argument that simulates the no-match route shows Add Food with the name filled in. It produces screenshots on iPhone, iPad and Mac, in light and dark mode, with "Banana bread" and a long name ("Grandma's sourdough banana bread with walnuts"). The rest of the form keeps its existing empty state, and only the name is filled in.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **No App Schema for nutrition**: custom intents may get weaker natural-language routing than schema intents.
    - **Mitigation**: the package task checks Xcode's schema list first and adopts any domain that fits. Otherwise `AppShortcutsProvider` phrases, parameter summaries and indexed entities give Siri the most to work with. This limit is recorded in the README.
- **The new Siri's macOS behaviour is unconfirmed**.
    - **Mitigation**: the same intents build for macOS and work in Shortcuts and Spotlight there regardless. Whether conversational Siri reaches them on the Mac is listed as unverified in the PR.
- **`AppIntentsTesting` may not run in a SwiftPM test target**.
    - **Mitigation**: fall back to calling `perform()` with injected dependencies in package tests, and keep `AppIntentsTesting` tests in `HealthTrackerTests`.
- **Persistent identifiers as entity IDs**: SwiftData's `PersistentIdentifier` must survive encoding, and CloudKit sync must not change it on the same device.
    - **Mitigation**: encode it with its `Codable` form and test a round trip. If it proves unstable, use `FoodEntry.syncID` (already a UUID) for entries, and add a stored UUID to Food under the usual additive schema rules (Plan Clarifications).
- **Spotlight index drift**: missed donations leave stale results.
    - **Mitigation**: one save observer covers every write path, including restore and merge, plus a versioned full reindex on launch.

</details>

<details>
<summary>Implementation Risks</summary>

- **Rules bypassed in intents**: an intent writing models directly would skip versions, tombstones or snapshots.
    - **Mitigation**: intents call only the HealthStore helpers named above. Package tests assert version bumps and tombstones.
- **Wrong food logged silently**: an over-eager match logs the wrong thing.
    - **Mitigation**: `.single` only for an exact name or name plus brand, with exactly one winner. Everything else disambiguates. Tests cover near-ties.
- **Apple-only code unverifiable in the VM**.
    - **Mitigation**: keep the logic in HealthCore, and rely on CI's macOS and iOS jobs for the package and app. The PR says what needs a real device and a live Siri to confirm.

</details>

<details>
<summary>Privacy Risks</summary>

- **Health data in Spotlight**: indexed Foods and entries appear in system search.
    - **Mitigation**: the user chose this (Plan Clarifications). The index is on-device and private by default, every intent requires an unlocked device, and weights and goals aren't indexed.

</details>

## Success Criteria

### Primary Success Criteria

1. `LogFoodIntent` logs exact single matches straight away into the meal and day `SpokenLogTarget` chooses, including several items in one save. It asks the user to choose between several matches, and asks for the amount when it doesn't fit. With any unmatched item it logs nothing and opens Add Food with that name filled in. Package tests prove each path.
2. `LogWeightIntent`, `ChangeFoodEntryIntent`, `ChangeWeightIntent`, `DeleteFoodEntryIntent` and `DeleteWeightIntent` write only through the HealthStore helpers. Tests show version bumps and tombstones, that deletes confirm, and that Health-origin weights are refused.
3. The question intents return answers that match `DaySummary`, `RemainingCalories` and `TrendReport` for seeded data, in the user's units.
4. Foods and food entries are donated to and removed from the Spotlight index on every save path, including restore and merge, as observer tests show.
5. Log, Today and Weight rows carry entity annotations, and every intent requires an unlocked device.
6. `swift test` passes in `Packages/HealthCore`, and CI passes on macOS, iPhone and iPad, including the new `HealthIntents` tests.
7. The UI test captures the prefilled Add Food form on iPhone, iPad and Mac, in light and dark mode, and the form meets the Demo Readiness checklist in `POST_EXECUTION.md`. The screenshots are in the PR description.

## Self Validation

After all tasks are complete:

1. In the VM, run `cd Packages/HealthCore && swift test`, and confirm the `SpokenFoodMatcher`, `SpokenLogTarget` and `SiriAnswers` suites run and pass.
2. Grep `Packages/HealthIntents` for `import SwiftUI`, `import UIKit`, `import AppKit` and `import HealthKit`, and confirm there are none. Grep its sources for direct `context.insert(` or `context.delete(` of HealthStore models outside the HealthStore helpers, and confirm there are none.
3. Confirm `project.yml` lists `HealthIntents` for both destinations, and that `.github/workflows/ci.yml` runs its package tests. Run `actionlint` on any workflow change.
4. Push the branch, and confirm with `gh run watch` that the macOS, iPhone and iPad jobs pass and that the `HealthIntents` test output lists the single, several and none, delete-confirmation and Health-origin refusal cases.
5. Download the CI screenshot attachments for the prefilled Add Food form (iPhone, iPad and Mac, light and dark, short and long names). Look at them to confirm the name is filled in, nothing else is, and the long name doesn't truncate badly. Check them against the Demo Readiness list, then embed them in the PR description per `POST_EXECUTION.md`.
6. Grep `Packages/HealthIntents` for `authenticationPolicy` and confirm every intent sets the unlocked-device requirement.
7. In the PR body, list what CI can't check: live Siri on iOS 27 and macOS 27, the Spotlight semantic search results, and real Health sync of a weight logged by Siri. Each is a manual check on a device.

## Documentation

- **README.md**: a "Siri and Shortcuts" section listing example phrases, what Siri can and can't do (no estimates, no recipes or reference foods yet, Health weights read-only), the Spotlight indexing and its privacy, and macOS caveats.
- **CLAUDE.md**: a convention bullet. Siri and App Intents code lives in `Packages/HealthIntents` (Apple-only: AppIntents and CoreSpotlight, never UI frameworks or HealthKit). Its rules live in HealthCore (`SpokenFoodMatcher`, `SpokenLogTarget`, `SiriAnswers`). Intents write only through HealthStore helpers, run in the app process, and never estimate or create Foods. Add the `swift test --package-path Packages/HealthIntents` command to Commands. Record Siri and Shortcuts as an exception to the Mac menu-command rule, next to the restore commands' exception.
- No change to `docs/backup-format.md`, because there's no schema or backup change.

## Resource Requirements

### Development Skills

- App Intents (entities, queries, `IndexedEntity`, disambiguation and confirmation, `AppShortcutsProvider`, `AppIntentsPackage`) and Core Spotlight on iOS 27 and macOS 27.
- SwiftData concurrency, for intents reading and writing the shared container.
- Swift Testing on Linux for HealthCore.

### Technical Infrastructure

- Xcode 27 with the iOS 27 and macOS 27 SDKs (CI's macOS runners). The VM covers HealthCore only.
- System frameworks only: AppIntents, CoreSpotlight and AppIntentsTesting. No new third-party dependency, no entitlement, no paid account and no network.

## Integration Strategy

The package sits beside `LabelScanning` and `HealthSync`. It depends on HealthCore and HealthStore, is linked by the app on both platforms, and is tested in CI's macOS job. The app owns the container and the save observer. Health sync needs no change, because Siri writes are ordinary saves in the app process.

## Notes

- If Xcode's App Schema list turns out to include a nutrition or health domain, adopting it replaces the custom intents' phrasing but not the HealthCore rules or the HealthStore write paths.
- Recipes (plan 10) and reference foods (plan 11) are out of scope. Supporting them later means adding candidates to `SpokenFoodMatcher`.
- Mac menu commands: Siri and Shortcuts are a recorded exception to CLAUDE.md's menu-command rule (Plan Clarifications). Add it to CLAUDE.md's exceptions alongside the restore commands.

### Change Log

- 2026-12-04: Refinement. One request can now log several foods in one save. Every intent requires an unlocked device, including questions. Added the `.needsAmount` match result for amounts that fit no serving. Recorded the Mac menu-command exception. Noted that Siri writes don't join the undo stack. Extended the UI evidence to iPad, with realistic and long-name sample data.

## Task Dependency Diagram

```mermaid
graph TD
    001[Task 1: SpokenFoodMatcher] --> 003[Task 3: HealthIntents entities and index]
    001 --> 004[Task 4: Intents and shortcuts]
    002[Task 2: SpokenLogTarget and SiriAnswers] --> 004
    003 --> 004
    004 --> 005[Task 5: App integration and UI test]
    005 --> 006[Task 6: Documentation]
```

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: HealthCore rules
**Parallel Tasks:**
- ✔️ Task 1: SpokenFoodMatcher
- ✔️ Task 2: SpokenLogTarget and SiriAnswers

### ✅ Phase 2: HealthIntents package
**Parallel Tasks:**
- ✔️ Task 3: Entities, queries, write helpers and Spotlight indexing (depends on: 1)

### ✅ Phase 3: Intents
**Parallel Tasks:**
- ✔️ Task 4: Siri intents, App Shortcuts and package tests (depends on: 1, 2, 3)

### ✅ Phase 4: App
**Parallel Tasks:**
- ✔️ Task 5: App integration, CI and the prefilled New Food UI test (depends on: 4)

### ✅ Phase 5: Documentation
**Parallel Tasks:**
- ✔️ Task 6: README and CLAUDE.md (depends on: 5)

### Post-phase Actions

### Execution Summary
- Total Phases: 5
- Total Tasks: 6

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-04

### Results
Siri and Shortcuts can log foods and weights, change and delete entries, and answer questions about today and trends, on iOS 27 and macOS 27. Spoken matching, log targets and answer wording live in HealthCore (Linux-tested). HealthStore gained `FoodEntry.log`, `FoodEntry.move` and `WeightEntry.log`. The new `Packages/HealthIntents` holds the intents, entities, Spotlight indexing and `SiriActions`, which writes only through HealthStore helpers inside `edit(undoManager: nil)`. The app registers the intents, annotates Log and Weight rows, and opens New Food with only the spoken name when a food isn't found. No schema or backup change and no new dependencies. Recipes (plan 10, merged during this plan) are logged like any food; "a portion" means a serving.

### Noteworthy Events
- Code review gate (verbatim):
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code stopped the shell command before it ran because it asks for approval before a command writes a file in this workspace, and no approval was given.\n\nThis is the command I tried to run:\n\n```bash\nprintf 'strikethroo-readiness:86317ce5-df17-41f4-a7a2-f5e7d7e4dcd7\\n' > strikethroo-readiness.txt\n```\n\n`printf` writes the string exactly as given, ending in one newline. I didn't try other commands like `tee` to get around the check. If you approve that command, or allow shell writes in this directory, I'll run it and check the file's bytes with `od -c`. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code stopped the shell command before it ran because it asks for approval before a command writes a file in this workspace, and no approval was given. This is the command I tried to run: ```bash printf 'strikethroo-readiness:86317ce5-df17-41f4-a7a2-f5e7d7e4dcd7\\n' > strikethroo-readiness.txt ``` `printf` writes the string exactly as given, ending in one newline. I didn't try other commands like `tee` to get around the check. If you approve that command, or allow shell writes in this directory, I'll run it and check the file's bytes with `od -c`. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}`
  The gate was run twice, only to capture its output; both runs skipped the same way.
- Independent review (fresh subagent over `git diff origin/main...HEAD`). Fixed: spoken times now keep the meal's own day; "two eggs and toast" in one item no longer drops the eggs; an empty food list logs nothing; "1 1/2" parses; a combined amount-and-meal change says both; the Spotlight indexer's comment no longer claims iCloud imports are covered. Ignored: a spoken time is not applied when moving into an existing meal (the answer stays accurate, and moving that meal would move its other entries), and Spotlight can lag for changes from other devices (a stale result resolves to nothing).
- The App Intents API names from the WWDC26 notes were checked against the Xcode 27.2 SDK through a scratch-branch probe (deleted afterwards): `needsToContinueInForegroundError` with a continuation is deprecated, so `LogFoodIntent` uses `supportedModes` with `.foreground(.dynamic)` and `continueInForeground`; `openAppWhenRun` and `requestConfirmation(result:)` were replaced.
- CI found three real bugs: `FoodEntry.log` left an entry behind when a later amount didn't scale (linking to a food inserts the entry); `EntityID` encoded the same identifier with different key orders, so Spotlight updates and deletions missed (now sorted keys); the Spotlight test caught it.
- UI test harness: the spoken name moved from a launch argument to `launchEnvironment`, since the simulator splits arguments like a shell and an apostrophe swallowed the rest. Swipe-then-tap scrolling failed on iPad once #71 made waits fast (a tap on a decelerating scroll view only stops it), so a shared slow-drag `scroll(to:in:)` helper replaced every `swipeUp`/`swipeDown` in the UI tests.
- Merges from main: recipes (SchemaV6) moved the Siri helpers onto the current model typealiases.
- Deviations: New Food opens in the Foods section; Today has no entry rows to annotate; `AskTrendIntent` takes fixed ranges only; an optional nil parameter means "not mentioned".

### Necessary follow-ups
- On macOS, food form sheets opened scrolled with the name row under the title bar (scan and Siri both); #75 fixed it on main, and the Mac screenshots after merging it open at the top.
- Live Siri, Spotlight semantic results and a Siri-logged weight reaching Apple Health need checking on a device.
- Reference foods aren't matched by Siri yet.
