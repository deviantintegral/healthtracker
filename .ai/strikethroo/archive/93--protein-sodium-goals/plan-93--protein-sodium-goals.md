---
id: 93
summary: "Set an optional daily Protein Goal (an amount to reach) and Sodium Limit (an amount to stay under) in My Goals, and see each day's amount against them in Today's Nutrients, with incomplete totals never shown as safely under the limit; stored as dated NutrientGoal records keyed by nutrient (SchemaV18, backup version 4)"
created: 2026-12-29
---

# Plan: Daily Protein and Sodium Goals

## Original Work Order

> You are drafting Strikethroo plan 93 for deviantintegral/healthtracker: **daily protein and sodium goals.** The app tracks 19 nutrients but only has a calorie goal.
>
> **Product direction (the coordinator's answers)**
>
> - **Two goals, both optional, both typed by the user.** Protein is a target to reach (at least N g a day). Sodium is a limit to stay under (at most N mg a day). Word them so that difference is obvious (for example *Protein Goal* and *Sodium Limit*; check `docs/ui-text.md` and its glossary).
> - **The app never suggests a number** for either: no per-kilogram protein formula, no default sodium limit, no warnings about the value. "Never estimate" applies. A plain note about what the number means is fine.
> - **Where they are set:** *Settings* > *My Goals*, in their own section, saving the way *Daily Goal* does (no Save button; follow that field's behaviour, undo, focus order and Mac conventions exactly).
> - **Where they show:** *Today*'s *Nutrients*, on the protein and sodium rows: the amount against the goal, a bar, and a clear state when the protein goal is reached or the sodium limit is passed, without colour as the only signal. Respect the incomplete-total marker ("≥"): when some of the day's foods don't state the nutrient, say so and never present an incomplete sodium total as safely under the limit. The Today inspector (Mac and iPad) explains the figure as it does for others. The Log's day view shows whatever Today's nutrients section shows there today, if it shows nutrients at all; don't add new screens.
> - **Not in this version** (list as follow-ups): Trends goal lines, Siri answers, the watch, widgets, the welcome flow, reminders, goals for other nutrients in the UI.
> - **Data model, built to extend.** Schema changes are additive only and can never be undone once in CloudKit Production, so design it once: a goal record keyed by the nutrient's raw value (the way nutrient values are stored as JSON keyed by raw value), so a later nutrient needs no schema change, with the UI offering only protein and sodium now. Whether a nutrient's goal is a target or a limit is a rule in HealthCore, not guessed from the value. Investigate and decide between a dated record like `CalorieGoal` (applies from the day it is set; setting twice in a day updates that day's record; past days keep the goal they had; a history list) and a single current value. The coordinator leans to the dated pattern for consistency with `CalorieGoal` and so past days stay truthful, unless you find a strong reason against it; say why either way. Handle sync duplicates the way per-day records do (reads pick one consistently), and `SetupHold` if it is a single-record type.
> - **All the schema rules:** SchemaV18 with a migration stage; every attribute encrypted (`.allowsCloudEncryption`) from the start; CloudKit-compatible (optional or defaulted, no unique); one named write helper in HealthStore that every write goes through; `UndoableModels.swift`; the backup format (`HealthBackup` optional fields, exporter, restorer, `BackupTests.theBackupCoversEveryStoredProperty`, `docs/backup-format.md`, and whether an older app restoring a newer backup silently loses a whole kind of record, which decides a format version bump); Fresh Start and restore behaviour; the regenerated `Packages/HealthStore/CloudKitSchema.ckdb`. After merge the owner must press Deploy in CloudKit Console before the next TestFlight upload: the plan must say so and list it for the owner.
> - **Logic in HealthCore** (progress, states, text, incomplete totals), tested on Linux. Views only draw it.
> - **Tests:** package tests first. For UI tests, extend an existing flow with the same launch settings (the goals/Today classes) rather than adding launches; evidence screenshots per the rules. CI fails on any warning.
> - **Docs:** `docs/guide/goals.md`, the tour if needed, `docs/architecture.md` data model, backup format.
> - **Overlap:** plan 92 (widgets) is in flight and reads today's totals; avoid depending on it. Name the files both plans are likely to touch.

## Plan Clarifications

The quote above leaves out only the instructions about how to write and deliver the plan. The user has seen none of these answers. The coordinator answered some in the work order, and confirmed the rest after reading this plan.

| Question | Answer | Source |
| --- | --- | --- |
| What do the two goals mean? | *Protein Goal* is an amount to reach. *Sodium Limit* is an amount to stay under. Both are optional and typed by the user. | Coordinator (for the user to review) |
| Does the app suggest or judge a number? | No. No formula, default or warning. A footer says what each number means. | Coordinator (for the user to review) |
| Where are they set and shown? | Set in *Settings* > *My Goals*, in a section of their own. Shown on *Today*'s *Nutrients* rows and explained in Today's inspector. | Coordinator (for the user to review) |
| What is left out? | Trends goal lines, Siri, the watch, widgets, the welcome, reminders, and goals for other nutrients in the UI. | Coordinator (for the user to review) |
| Dated records or one current value? | Dated records, as `CalorieGoal` has. See [The model](#the-model) for the reasons. | Coordinator (for the user to review) |
| Is backward compatibility needed? | Yes, for data: every older store migrates, every older backup restores. An older app refuses a newer backup with its existing "update the app" message. | Coordinator (for the user to review) |
| How does the user stop using a goal? An empty *Daily Goal* field saves nothing, so emptying the field can't mean "no goal". | *Clear Protein Goal* and *Clear Sodium Limit* buttons, each inside its goal's row and shown only while that goal is set. They apply from today, can be undone, and offer the Undo banner on iPhone and iPad. Emptying a field saves nothing, as for *Daily Goal*. | Coordinator (for the user to review) |
| Where does the section go in *My Goals*? | After *Profile*, before the history. *Weight Goal* and *Profile* feed the *Daily Goal*, so those stay together. | Coordinator (for the user to review) |
| Where does their history show? | In a second list, *Protein and Sodium History*, under *Goal History*. Mixing them would need a label on every calorie row. | Coordinator (for the user to review) |
| A goal is set, foods are logged, but none lists the nutrient. Today has no row for it. | The row shows anyway, with "Not listed". A sodium limit must not vanish on the days it can't be checked. | Coordinator (for the user to review) |
| Nothing is logged yet. | *Nutrients* still says "Nothing logged today.", with no goal rows. | Coordinator (for the user to review) |
| The Trends inspector draws a chosen day with the same *Nutrients* section. Does it show the goal? | Yes, the goal that day had. It is the same shared view, it already shows that day's *Daily Goal*, and it is the only place a past day's goal can be seen. No goal line is added to a chart. | Coordinator (for the user to review) |
| Is a sodium total exactly at the limit over it? | No. Amounts compare as they are shown, to one decimal, so a row that reads "2,300 mg of 2,300 mg" is never "over", and "120 g of 120 g" is always reached. | Coordinator (for the user to review) |
| Does an unsettled total look different apart from its words? | Yes. Its bar is grey instead of tinted, so a sodium bar that is partly full doesn't look like good news. | Coordinator (for the user to review) |
| Is over the limit a warning? | No. The row states it with a symbol and words in the usual tint, as *Calories Over* stays neutral. | Coordinator (for the user to review) |
| Can a person on iPhone reach *My Goals* from a nutrient row? | Not in this version. The rows stay plain there, as every nutrient row is. The Mac and iPad inspector has *Change Goal*, once a goal is set. | Coordinator (for the user to review) |
| Do the goals need Mac menu commands? | No new ones. Like *Daily Goal* and *Weight Goal*, they are set in the Settings window (⌘,), and undone with *Edit* > *Undo*. | Coordinator (for the user to review) |

## Executive Summary

The user can type a daily *Protein Goal* and a daily *Sodium Limit* in *My Goals*. *Today*'s *Nutrients* then shows each amount against its goal, with a bar and a line that says where the day stands: "36 g under goal", "Goal Reached", "500 mg under limit" or "300 mg over limit". When some foods don't list the nutrient, the row says the total may be higher and gives no "under limit" figure.

Goals are stored as a new `NutrientGoal` model, one record per nutrient and effective day, keyed by the nutrient's raw value. It follows `CalorieGoal`: a goal applies from the day it is set, and past days keep the goal they had. A record with no amount means the goal was cleared from that day. A later nutrient then needs a HealthCore rule and a field in the UI, but no schema change.

Every rule (which nutrients can have a goal, target or limit, which record wins, the state, the wording) is in HealthCore and tested on Linux. The work also carries SchemaV18, backup format version 4 and the regenerated CloudKit schema file. After the merge, **the owner must deploy the schema to CloudKit Production before the next TestFlight upload**.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Only calories have a daily goal. | Protein and sodium can have one each. | The app already totals both. The user has nothing to compare them with. |
| *My Goals* has *Daily Calorie Goal*, *Weight Goal*, *Profile* and *Goal History*. | Adds *Protein and Sodium* after *Profile*, and *Protein and Sodium History* last. | Goals are set in one place. |
| A nutrient row on *Today* is a name and an amount. | The protein and sodium rows with a goal also show the goal, a bar and a state line. Other rows don't change. | The amount means little without the goal. |
| An incomplete total shows "≥" and a footer. | The goal's row also says so on its own line, with no "under limit" figure. | An incomplete sodium total isn't evidence of being under the limit. |
| Today's inspector lists the foods behind a nutrient. | With a goal, it starts with the goal, the state, since when it applies, and *Change Goal*. | The *Daily Goal* and *Calories Remaining* are explained this way. |
| SchemaV17, backup version 3. | SchemaV18 with `NutrientGoal`, backup version 4 with `nutrientGoals`. | An older app would silently lose the goals from a version 3 file. |

### Background

- **Calorie goal, the pattern to follow.** `CalorieGoal` (`SchemaV17.swift`) holds the start of its effective day, a time zone, an amount and `createdAt`. `CalorieGoalSelector` (HealthCore) picks the latest goal starting on or before a day. `CalorieGoal.set` (`Queries.swift`) updates the day's record or inserts one. `GoalSettingsSection` is the self-saving field: it saves on focus loss, on Return and when Settings closes, saves only a changed value above zero, and on the Mac Return also ends editing so *Edit* > *Undo* is the goal's.
- **Today's rows.** `DayNutrientsSection` (`DaySummarySections.swift`) draws one `InspectorNutrientRow` for each nutrient at least one food lists. *Today* and the Trends inspector's day details both use it. **The Log's day view shows no nutrients** (`LogView.todayNutrients` is Today-only), so it doesn't change.
- **Incomplete totals.** `DailyNutrition.total(logged:)` marks a nutrient incomplete when some entries don't list it, or list it as a partial sum. A nutrient no entry lists is missing from the totals altogether.
- **Number format.** `Nutrient.format` (up to one decimal) lives in the app's `Units.swift`, out of HealthCore's reach.
- **`SetupHold`.** A day's goal is a one-record type: `CalorieGoal.set` checks the hold. The welcome won't set nutrient goals, but on the Mac the Settings window may be open while the welcome is.
- **Precedent for the schema.** Plan 90 (SchemaV17, `RestaurantMenu`) added a model with a lightweight stage and raised the backup version for the same reason as here.

## Architectural Approach

```mermaid
flowchart LR
    subgraph HealthCore [HealthCore, tested on Linux]
        RULE[NutrientGoalRule<br/>target or limit]
        SEL[NutrientGoalSelector<br/>which record wins, history]
        PROG[NutrientGoalProgress<br/>state and share]
        TEXT[NutrientGoalText<br/>shown and spoken]
        BK[HealthBackup v4]
    end
    subgraph HealthStore
        V18[SchemaV18 NutrientGoal]
        SET[NutrientGoal.set]
        SUM[DaySummary]
    end
    subgraph App
        FORM[My Goals section and history]
        ROWS[Nutrients rows]
        INSP[Today inspector]
    end
    FORM --> SET --> V18
    SET --> SEL
    V18 --> SUM
    V18 <--> BK
    RULE --> PROG
    SEL --> SUM --> PROG --> TEXT
    TEXT --> ROWS
    TEXT --> INSP
```

### The model

**Objective**: store the goals once, in a shape that never needs changing.

`NutrientGoal` is a new main-store model in SchemaV18. Every attribute is encrypted from the start. None is unique, and each is optional or has a default.

| Attribute | Type | Meaning |
| --- | --- | --- |
| `nutrientRaw` | String, default empty | The `Nutrient` raw value. An unknown one, from a newer app, is ignored by screens but kept, exported and restored. |
| `amount` | Double, optional | In the nutrient's canonical unit. No value means no goal from this day. |
| `effectiveFrom` | Date | Start of the effective day, in `timeZoneIdentifier`. |
| `timeZoneIdentifier` | String | As on `CalorieGoal`. |
| `createdAt` | Date | Names the record for `SetupHold`, as for the other goals. |
| `updatedAt` | Date | Set by every write. Breaks ties between a day's records. |

**Dated records, not one current value.** There is no strong reason against them, and three for them:

1. A past day stays truthful. The Trends inspector shows any day through the same view, and a later Trends goal line needs the goal each day had. A single value could never supply it afterwards.
2. It is the behaviour *My Goals* already explains: "Past days keep the goal they had."
3. The selection and same-day rules already exist for `CalorieGoal` and are understood.

The cost is that clearing needs a record of its own, because deleting the records would rewrite the past. That is what the empty `amount` is for. Zero can't stand for "cleared": a later limit of 0 g (trans fat, say) is a real goal.

**Two deliberate differences from `CalorieGoal`:**

- **`updatedAt`.** A calorie goal's tie-break is `createdAt`, so a goal corrected later in the day can lose to another device's older number. The schema can't be changed later, so the field goes in now.
- **The kind isn't stored.** Whether a goal is a target or a limit depends on the nutrient, in HealthCore. If a user ever needs to choose, an optional attribute can be added then.

SchemaV17 is frozen as earlier versions were, the typealiases move to SchemaV18, and the V17 → V18 stage is lightweight: no store has a nutrient goal yet. Every place that names the newest schema moves with it (`HealthStoreContainer`, `CloudKitSchema.swift`, `UserData`, `CloudEncryptionTests`, `SetupHoldTests`).

### Rules in HealthCore

**Objective**: decide everything on plain values, where Linux can test it.

- **`NutrientGoalRule`** says whether a nutrient can have a goal and which kind: protein a target, sodium a limit, any other none. Energy never has one: it has the *Daily Goal*. A record for a nutrient with no kind is ignored.
- **`NutrientGoalSelector`** picks the record for a nutrient and a day: the latest effective day on or before it, then the latest `updatedAt`, then `createdAt`, then the amount, so two devices always agree. When the winner has no amount, there is no goal. It also builds the history: newest first, one row per nutrient and day (the winner), leaving out a cleared record with no goal before it to clear.
- **`NutrientGoalProgress`** takes the kind, the goal, the day's total (missing when no food lists the nutrient) and whether it is incomplete. It gives the bar's share (0 to 1) and one state from the table below. It compares amounts rounded as they are shown, and takes the difference from the rounded amounts, so the row's three numbers always add up. A goal of zero, which only a later nutrient or an edited backup could hold, has a full bar once anything is eaten, as `CalorieBudget` does.
- **`NutrientGoalText`** words each state for the row, and in a spoken form for VoiceOver with no symbols ("At least 1,800 milligrams of 2,300 milligrams. May be higher: some foods don’t list it.").
- **Which rows show** is a HealthCore rule too: the nutrients some food lists, plus those with a goal once anything is logged, in label order.

`Nutrient.format` moves from the app to HealthCore with a locale parameter, so rows and state lines share one format.

| Kind | Total | Amount on the row | State line | Symbol |
| --- | --- | --- | --- | --- |
| Goal | Complete, below | 84 g of 120 g | 36 g under goal | none |
| Goal | At or above, complete or not | 126 g of 120 g, or ≥ 126 g of 120 g | Goal Reached | checkmark |
| Goal | Incomplete, below | ≥ 84 g of 120 g | May be higher: some foods don’t list it | none |
| Limit | Complete, below | 1,800 mg of 2,300 mg | 500 mg under limit | none |
| Limit | Complete, equal | 2,300 mg of 2,300 mg | At limit | none |
| Limit | Complete, above | 2,600 mg of 2,300 mg | 300 mg over limit | exclamation mark in a circle |
| Limit | Incomplete, at or below | ≥ 1,800 mg of 2,300 mg | May be higher: some foods don’t list it | none |
| Limit | Incomplete, above | ≥ 2,600 mg of 2,300 mg | At least 300 mg over limit | exclamation mark in a circle |
| Either | No food lists it | Not listed | Goal 120 g (or Limit 2,300 mg). None of the foods list it | none |

An incomplete total settles two states for certain: a protein goal it already reaches, and a sodium limit it already passes. It can never settle "under limit". That row gives no figure for what is left. Its bar is grey instead of tinted, as a second cue beside the "≥" and the line. With no total there is no bar.

The wording has no "left" or "to go", so it reads correctly for today and for a past day.

### Writes, undo and duplicates

**Objective**: one helper that every write goes through.

`NutrientGoal.set` in HealthStore takes a nutrient, an amount (or none, to clear), the day and the time zone. It updates the record that wins for that nutrient and day, stamps `updatedAt`, and deletes that day's other records for the same nutrient, as `DailyActivityStore.upsert` does. With none that day it inserts one. While a `SetupHold` is on, it neither changes nor deletes a record this device didn't create, and it reports the one it inserts to the hold. `SetupHold`'s counts and `discard` include the new type, and `UserData.exists` counts a nutrient goal as the user's data.

The app calls it inside `ModelContext.edit(undoManager:_:)`. The undo names are "Set Protein Goal", "Set Sodium Limit", "Clear Protein Goal" and "Clear Sodium Limit". `NutrientGoal` gets its extension in `UndoableModels.swift`, with every stored property. An undo then also brings back a deleted duplicate.

`DaySummary` gains the goals in effect that day, by nutrient, with the day each started. Siri and the watch also load a `DaySummary`. They ignore the new values.

### Backup, restore and Fresh Start

**Objective**: a backup holds the goals, and no app loses them silently.

- `HealthBackup` gains an optional `nutrientGoals` array. A record has `nutrient`, `amount`, `cleared`, `effectiveFrom`, `timeZone`, `createdAt` and `updatedAt`. **`cleared` is explicit** because decoding is lenient: without it, a damaged amount would read as a cleared goal. A record needs `nutrient`, `effectiveFrom`, and either a finite amount of zero or more or `cleared`. Anything else is skipped and counted as damaged.
- **The format version goes up to 4.** An app that knows version 3 would ignore the array and drop every nutrient goal on restore, which is the rule's "whole kind of record". Such an app refuses the file and says to update. Versions 1 to 3 keep decoding, their fixtures keep passing, and a version 4 fixture is added.
- A restore replaces the goals through the write helper, oldest first, then deletes the rest, as it does for calorie goals. A file without the array restores as no nutrient goals.
- Fresh Start removes them, because it restores an empty backup. *Backup & Restore* counts a nutrient goal as data, so export and Fresh Start aren't disabled in a store that has nothing else. The restore warning and the Fresh Start list say "goals" instead of "calorie goals". The restore sheet's *Records* counts stay as they are: they leave out weight goals, profiles and menus too.

### My Goals

**Objective**: set, change and clear each goal the way *Daily Goal* works.

A new *Protein and Sodium* section follows *Profile*. It has a *Protein Goal* row (g) and a *Sodium Limit* row (mg). Each row is one view, given its nutrient, that copies `GoalSettingsSection`'s behaviour: whole numbers; saves on focus loss, Return and close; writes nothing for an empty, zero or unchanged value; shows a change made by undo, sync or another window unless the user is typing; Return ends editing on the Mac. Its modifiers go on the row, not the section. The rows aren't on a welcome page, so they don't report to `UnsavedFields`.

The footer reads: "Protein is an amount to reach, and sodium an amount to stay under. Each applies from today. Past days keep the goal they had."

**The clear button sits inside its goal's row, under the field, never in a row of its own.** Moving from the protein field to the sodium field saves the protein goal, and so would insert a new row above a field that has just taken focus. That has cost a field its focus on the Mac (#365) and hung the iPad. Clearing also empties the field, as *Clear Weight Goal* does, so a number being typed isn't saved afterwards.

Clearing shows the banner "Cleared Protein Goal" or "Cleared Sodium Limit" on iPhone and iPad, through `UndoOffer.after` and the pane's existing `.undoBanner`.

*Protein and Sodium History* is the last section, and shows once there is history. A row has the date with "Protein Goal" or "Sodium Limit" under it, and the amount, or "No goal" or "No limit" where it was cleared.

### Today and its inspector

**Objective**: show the state at a glance, and explain it on request.

In `DayNutrientsSection`, a nutrient with a goal draws the row from the table above: name and amount on the first line, `ShareBar` under it, then the state line with its symbol. `ShareBar` gains a grey style for an unsettled total and keeps one tint for every other state, as the calorie bar does. At accessibility text sizes the amount goes under the name. The row stays one accessibility element, keeps its identifier (`today-nutrient-protein`) and tag, and reads the spoken text. On iPhone it stays a plain row.

`DaySummaryReader` and the Trends inspector's day details also query `NutrientGoal`, so they redraw when a goal changes.

In Today's inspector, a nutrient with a goal starts with a section: *Protein Goal* or *Sodium Limit* with its amount, the state line, *In effect since*, and *Change Goal*, which opens *My Goals*. The foods and "Not listed by" follow as they do now. A nutrient with a goal that no food lists shows its explanation instead of "Nothing Selected". Without a goal, nothing changes.

### CloudKit schema and deployment

**Objective**: keep the committed schema true, and make sure Production has it before testers do.

`Packages/HealthStore/CloudKitSchema.ckdb` gains a `CD_NutrientGoal` record type. It uses only kinds of attribute the schema already has, so the manual comparison with Core Data on the TestFlight page isn't needed. The file is generated on a Mac. If no Mac VM is available, add the record type following `CD_CalorieGoal`'s pattern and let `CloudKitSchemaFileTests` in CI's macOS job prove it matches the models exactly. The pull request then says how the file was made.

**For the owner, after the merge:** the *CloudKit schema* workflow imports the file into Development and opens the issue "CloudKit Production schema is behind". Press *Deploy Schema Changes* in CloudKit Console ([step 9](../../../../docs/testflight.md#9-deploy-the-cloudkit-schema-to-production)). TestFlight uploads fail until then. The deploy can't be undone, so the attribute names and types above are the part of this plan to review most carefully.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **The model is permanent once deployed**: a wrong name, type or missing encryption can't be fixed in Production.
    - **Mitigation**: the attribute table is reviewed before any code. `CloudEncryptionTests` and the Linux schema check fail on an unencrypted field.
- **An older app on another device**: it ignores the new record type, so it shows no goals, and it refuses a version 4 backup.
    - **Mitigation**: its first-launch check already skips record types it doesn't know (`ICloudDownload.deviceHolds`), and the refusal says to update the app. The pull request says to update every device.
- **Two devices set a goal for the same day**: both records sync.
    - **Mitigation**: every read uses `NutrientGoalSelector`, which has a full tie-break, and the next write removes the loser.

</details>

<details>
<summary>Implementation Risks</summary>

- **A sodium total that looks safe but isn't**: the main way this feature could mislead.
    - **Mitigation**: `NutrientGoalProgress` has no "under limit" state for an incomplete total, so a view can't draw one. Tests cover each row of the state table.
- **Both Mac VMs were unreachable when this was planned**: app and HealthStore code can't be built on Linux.
    - **Mitigation**: do the HealthCore work first, try `run.sh`, and on exit status 75 let CI build it. The pull request lists what is unverified.
- **Row height on iPhone**: a bar inside a list row has caused layout loops before (`ShareBar`'s comment).
    - **Mitigation**: reuse `ShareBar`, not `ProgressView`, and don't put it in a new `ViewThatFits`.

</details>

<details>
<summary>Integration Risks</summary>

- **Plan 92 (widgets) is in flight** and reads today's totals. Neither plan depends on the other. Files both may touch: `HealthStore/DaySummary.swift`, `HealthStoreContainer.swift`, `HealthTracker/Today/TodayView.swift`, `project.yml` (92 only, as far as known), `AGENTS.md`, `docs/guide/goals.md`, `docs/architecture.md`, `docs/ui-text.md`, `docs/README.md` and `.github/scripts/ui-test-*`.
    - **Mitigation**: this plan only adds to `DaySummary`. Whoever merges second merges `main`. If plan 92 also adds a schema version, the second takes the next number.

</details>

## Success Criteria

### Primary Success Criteria

1. A user can set, change, clear and undo each goal in *My Goals* on iPhone, iPad and Mac, with the same saving behaviour as *Daily Goal*.
2. *Today* shows every state in the table with the right words, bar and symbol. No state relies on colour alone.
3. An incomplete sodium total at or below the limit never reads as under it, on screen or in VoiceOver.
4. Changing or clearing a goal today leaves the goal a past day shows unchanged.
5. The app never offers, prefills or comments on a number.
6. A V17 store migrates to V18 with its data intact. A version 4 backup restores every goal, including cleared ones and ones for unknown nutrients. The version 1, 2 and 3 fixtures still pass.
7. Two records for one day resolve the same way in any order, and a write leaves one.
8. CI is green with no warnings, and the committed CloudKit schema matches the models.
9. The pull request has screenshots of every changed screen on iOS and macOS that meet the Demo Readiness checklist in `POST_EXECUTION.md`, and names the CloudKit deploy as the owner's step.

## Self Validation

1. Run `swift test` in `Packages/HealthCore`. Confirm tests ran for: each row of the state table; rounding at the goal (119.96 g of 120 g is reached, 2,300.04 mg of 2,300 mg isn't over); a goal of zero; the winner with the same day in two time zones and with equal times; a cleared goal; the history; shown and spoken text in Canadian and French Canadian number formats; backup version 4 and each earlier fixture; a damaged amount that is skipped, not read as cleared.
2. Run the CloudKit schema check on the committed file: `swift run --package-path Packages/HealthCore CloudKitSchemaTool check Packages/HealthStore/CloudKitSchema.ckdb`. It must exit 0. Read `CD_NutrientGoal` and confirm that every value field is `ENCRYPTED`.
3. Run `scripts/mac-vm/run.sh packages`, then `build`. Confirm HealthStore tests ran for: migration from V17; set, change and clear on one day and on later days; duplicate removal; undo and redo of each; `SetupHold` (another device's record untouched, `discard` removes only this device's); backup, restore and Fresh Start; undo, backup and encryption coverage. On exit status 75, read the same results from CI's log.
4. Extend existing UI flows. Seed goals with new launch arguments, and give one food in each Today seed a sodium value, so its total is incomplete.
    - `TodayTests.testSummaryStates`: the first launch has a protein goal not reached and an incomplete sodium total under its limit. The second has the goal reached and the limit passed. Check the words, not only that the rows exist.
    - `TodayTests.testGoalSavesOnlyChanges`: in the same launch, type a protein goal, move straight to the sodium field and type there (the focus case above), close Settings, check Today's rows, then clear one and undo it. Keep the test within 180 s of iPhone CI time, and raise the class's line in `ui-test-budget.txt` on purpose if it needs it.
    - `TodayInspectorTests.testSelectRowsAndSeeWhyInTheInspector`: select the sodium row and check the goal's section and "Not listed by".
    - `SettingsTests.testKeyboardDoneClearsTheLastField`: the last number field is now *Sodium Limit*.
    - Leave `WeightGoalTests` unchanged: editing it adds about 7 minutes to the pull request's iPhone run, and its order test compares only the older controls, so it should still pass.
5. Take evidence screenshots in the existing evidence tests: Today's rows in light, dark and larger text (`TodayTests`), the *My Goals* section empty and filled, and at the largest text (`SettingsTests`), and the inspector in dark mode (`TodayInspectorTests`). Use realistic amounts (120 g and 2,300 mg against a day of named foods). Record the flow set → Today → clear → undo as the numbered screenshots the repository uses for video. Add the `ui-evidence` label once the code is final, for iPad, then remove it.
6. Look at every screenshot. For each state, confirm that the row reads correctly in greyscale, that no text is cut off, and that no incomplete sodium row says "under limit".
7. Search the diff for a `NutrientGoal` inserted or deleted outside the helper, `SetupHold`, the restorer and undo. There must be none. Search it for a suggested or default amount. There must be none outside tests and seeds.
8. Run `scripts/check-ui-test-map.sh`, `scripts/check-ui-patterns.sh` and `.github/scripts/check-ui-apostrophes.sh`.

## Documentation

This plan updates the documentation and `AGENTS.md`:

- **`docs/guide/goals.md`**: a section on setting a *Protein Goal* and *Sodium Limit*, and how to read their rows, incomplete totals included.
- **`docs/guide/tour.md`**: the *Today* inspector line mentions the goal behind a nutrient.
- **`docs/guide/backup.md`** and **`docs/guide/icloud.md`**: the lists of what is held, replaced, erased and synced.
- **`docs/ui-text.md`**: glossary rows for *Protein Goal*, *Sodium Limit*, *Protein and Sodium* and the state lines, and the *My Goals* row's order. "Goal Reached" now also covers protein.
- **`docs/architecture.md`**: `NutrientGoal` in the data model, and the newest schema version.
- **`docs/backup-format.md`**: version 4, the `nutrientGoals` record and its required fields, and the new fixture.
- **`docs/ui-tests.md`**: the new seed arguments.
- **`AGENTS.md`**: `NutrientGoal.set` under per-day records and Goals; the rules' owners in HealthCore; that a goal is never suggested; that an incomplete total is never "under limit"; backup version 4 beside version 3 as a bump made because a kind of record would be lost.

## Resource Requirements

### Development Skills

SwiftData versioning under CloudKit's rules, SwiftUI forms and lists on iOS and macOS, accessibility text, and XCUITest.

### Technical Infrastructure

Linux for HealthCore. A Mac VM (`scripts/mac-vm/run.sh`) or CI for HealthStore, the app, the UI tests and the CloudKit schema file. No new dependency and no new data source.

### From the Owner

One step after the merge: deploy the CloudKit schema to Production, before the next TestFlight upload.

## Integration Strategy

One pull request, titled `feat(goals): set a daily protein goal and sodium limit`. The schema, the backup and the UI ship together, so no build has the model without its backup.

## Notes

### Follow-ups, not in this plan

- Goal lines for protein and sodium in *Trends*.
- Siri answers that mention the goal, and the goals on the Apple Watch and in widgets.
- Setting them in the welcome, and reminders about them.
- Goals for other nutrients. Each needs a kind in `NutrientGoalRule` and a row in *My Goals*, and no schema change.
- `CalorieGoal`'s tie-break by `createdAt` has the weakness described under [The model](#the-model). It is left as it is.

### Change Log

- 2026-12-29: Created from the coordinator's work order.
- 2026-12-29 (refinement, checked against the code): Put each clear button inside its goal's row, because inserting a row above a focused field is a known fault. Corrected the older-app risk (the first-launch check skips unknown record types) and which callers load `DaySummary`. Defined the rounded difference and a goal of zero. Named the restore and Fresh Start texts. Recorded three more decisions in the clarifications.
- 2026-12-29: The coordinator confirmed every clarification and the model. Generated the tasks.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 1: HealthCore rules] --> 002[Task 2: SchemaV18 and helper]
    002 --> 003[Task 3: Backup version 4]
    002 --> 004[Task 4: My Goals]
    002 --> 005[Task 5: Today and inspector]
    003 --> 006[Task 6: UI tests]
    004 --> 006
    005 --> 006
    003 --> 007[Task 7: Docs]
    004 --> 007
    005 --> 007
```

No circular dependencies.

### ✅ Phase 1: Rules
**Parallel Tasks:**
- ✔️ Task 1: Add the nutrient goal rules and wording to HealthCore

### ✅ Phase 2: Schema
**Parallel Tasks:**
- ✔️ Task 2: Add NutrientGoal in SchemaV18 with its write helper, undo and SetupHold (depends on: 1)

### ✅ Phase 3: Backup and screens
**Parallel Tasks:**
- ✔️ Task 3: Back up and restore nutrient goals in format version 4 (depends on: 2)
- ✔️ Task 4: Add Protein and Sodium to My Goals, with history (depends on: 2)
- ✔️ Task 5: Show the goals on Today's Nutrients and in its inspector (depends on: 2)

### ✅ Phase 4: UI tests and docs
**Parallel Tasks:**
- ✔️ Task 6: Extend the Today, inspector and Settings UI tests (depends on: 3, 4, 5)
- ✔️ Task 7: Document protein and sodium goals (depends on: 3, 4, 5)

### Execution Summary
- Total Phases: 4
- Total Tasks: 7

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-29

### Results

You can set a *Protein Goal* and a *Sodium Limit* in *My Goals*, and see each day against them in *Today*'s *Nutrients*, its inspector and the *Trends* day details. Goals are dated `NutrientGoal` records in SchemaV18, carried by backup format version 4. All seven tasks are complete.

### Noteworthy Events

- Both Mac VMs were unreachable, so CI makes the first build of the HealthStore, app and UI test code. Its result is on pull request 460, not here.
- `CloudKitSchema.ckdb` was generated on Linux with the repository's own `CloudKitSchema` library, after the unchanged file was reproduced byte for byte. CI's `CloudKitSchemaFileTests` checks it.
- Code review gate: skipped, because no reviewer passed its readiness check in this VM.
- An independent review found nothing major. Fixed: a stale number in a goal field after an outside change, field names for VoiceOver, two test reliability risks, and a glossary sentence. Left: the restore preview doesn't count these goals, as planned, and as it doesn't count saved menus.
- `main` gained `docs/device-testing.md` meanwhile. It now has a step for syncing these goals.

### Necessary follow-ups

- The owner presses *Deploy Schema Changes* in CloudKit Console before the next TestFlight upload.
- `GoalSettingsSection` can show a stale number in the same rare case that was fixed here for the new fields.
- The follow-ups listed under [Notes](#follow-ups-not-in-this-plan).
