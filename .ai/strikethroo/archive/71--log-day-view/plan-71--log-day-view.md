---
id: 71
summary: "Make the Log's day view easier to read and act on: a compact calorie summary under the day bar, a Today/Yesterday/weekday day label with swipe between days, meals ordered by time, Move To for logged foods, Meal and Date fields in the logged-food editor, a + menu with Add Food first, and larger-text and VoiceOver fixes"
created: 2026-12-16
---

# Plan: Log Day View

## Original Work Order

> Write Strikethroo plan 71, "Log day view". Source: UX findings A5, A6, A7, A8, A14 and A18 from the 2026-12-16 UX review of daily logging on iPhone (`coordinator/ux-review/findings-A-logging.md`, reviewed against `a40ac8c`):
>
> - **A5** (high): "While I'm logging dinner I can't see how many calories I have left. I keep switching to Today." The Log shows per-meal energy only. Suggested: a compact summary under the day bar from `DaySummary.load`: "616 kcal eaten · 1,734 kcal left" (or "over", or eaten only without a goal), with Today's wording rules from HealthCore.
> - **A6** (med): "Is this today?" The day bar reads "Dec 16, 2026"; the only cue is that the Today button is missing. No weekday. Changing day needs the small chevrons; no swipe. Suggested: "Today", "Yesterday" or "Tue, Dec 15" as the label of a button that opens the date picker; a swipe on the day bar (safer than on the list, which has swipe-to-delete).
> - **A7** (med): "My 3 pm snack shows below my 6 pm dinner." Meals are ordered by type, then time, and Snack is last. Suggested: order saved meals by time; keep empty meals in a fixed order or at their typical time; put the rule in HealthCore's `EmptyMeals`.
> - **A8** (med): "I logged the yogurt under Lunch by mistake. How do I move it?" On iPhone it's long-press, Cut, find the other meal's ⋯, Paste; drag isn't available (issue #192). Suggested: a "Move to" submenu in the entry's context menu listing the day's other meals (saved and empty), calling `Meal.moveIn` or `Meal.paste(_:moving:intoNewMealAt:…)`. Keep Cut/Copy/Paste.
> - **A14** (med): "The + at the top makes a meal, not a food." The Log's only toolbar button is New Meal, a rare action. Suggested (c): make the toolbar + a menu: "Add Food to Lunch" (the meal for the current hour) first, "New Meal…" second.
> - **A18** (low): Larger text and VoiceOver gaps in the Log (from code). The Log Again banner is a fixed `HStack` in a capsule and will clip at accessibility sizes. Meal headers are one `HStack` (name, time, energy, menu). Star buttons read "Add to Favourites" without the food's name. Suggested: `ViewThatFits` for the banner, wrap the header's energy under the title at large sizes, label stars "Add Banana to Favourites", and add an evidence test for the Log, Add Food and the amount screen at an accessibility size.
>
> Added by the user (2026-12-16), passed on by the coordinator: "You should be able to change the meal a food is logged with, and the date, while editing a food." In the logged-entry editor (iPhone sheet and the Mac/iPad Log inspector), add Meal and Date controls. Changing them moves the entry only through `Meal.moveIn` / `FoodEntry.move` (keeps createdAt, bumps the Health sync version, deletes an emptied source meal), into an existing meal of that type on the target day or a new one created with the entry (never store an empty meal), as one undoable change. The coordinator decides whether time is editable too, what happens when the target day has two meals of the same type, and the Mac menu command (for example, reuse Move To). This complements A8's Move To: one implementation, two entry points.
>
> User decisions (2026-12-16): A7, logged meals ordered by time, not type; empty placeholder meals keep the usual order around them (rule in HealthCore). Plan 69 (in progress on another branch) puts today's full log on Today with the calorie summary on top; the Log tab stays and still edits today. Plan 71 must fit with that: build on plan 69's shared meal-list component where possible, and implement after plan 69 merges. The coordinator judges A5, A6, A8, A14 and A18. Anything with high rework risk is left open for the user. Mac rules apply (menu commands with shortcuts, undo, multiple windows).

## Plan Clarifications

The plan was written autonomously from the user's decisions above. **User** rows are the user's answers (2026-12-16). **(Coordinator)** rows were judged in planning from the findings, the code at `a40ac8c` and CLAUDE.md; each gives its reasoning so the user can overturn it. No row is left open: none of these choices is costly to reverse (each is one HealthCore rule or one view), so none was judged a high rework risk.

| Question | Answer |
| --- | --- |
| **User.** How are the Log's meals ordered (A7)? | **By time.** Saved meals sort by their time, whatever their type. Empty placeholder meals keep the usual order around them. The rule lives in HealthCore. |
| **User.** How does this fit with plan 69? | Plan 69 puts today's full, editable log on Today under a calorie summary, reusing the Log's components; the Log tab stays and still edits any day. Plan 71 builds on plan 69's shared meal list and calorie summary, and is implemented only after plan 69 merges. |
| **(Coordinator)** What does "the usual order" mean for empty meals (A7)? | **Their type's typical time** (`EmptyMeals.typicalTime`: Breakfast 8:00, Lunch 12:00, Snack 15:00, Dinner 18:00), the reviewer's recommendation. An empty meal the user gave a time (Edit Meal…) sorts by that time. Today's empty meals still show the clock but sort by typical time, so the order doesn't change as the minutes pass (the current code relies on that). At equal times a saved meal comes first, then meal-type order. Reasoning: "usual order around them" reads as "where that meal usually falls in the day", which only a time can express once saved meals are by time. Consequence to check: with nothing logged, Snack (15:00) now shows before Dinner (18:00). If the user meant the old Breakfast, Lunch, Dinner, Snack sequence instead, only the HealthCore rule and its tests change. |
| **(Coordinator)** What does the Log's summary show, and on which days (A5)? | **One line under the day bar, for whichever day is shown, on every platform**: eaten and left ("616 kcal eaten · 1,734 kcal left"), eaten and over, or eaten only with no goal. "Left" is the same figure as Today's Calories Remaining for that day (goal, eaten and Active Energy, `RemainingCalories`), using that day's goal in effect. It reuses plan 69's calorie summary component in a compact form, and is read-only (Today's goal shortcut stays on Today). Reasoning: the user is in the Log when they need the number; one line keeps the meals in view on iPhone; any day, because past days are where people catch up. |
| **(Coordinator)** How is the day labelled, and how do you change day (A6)? | **"Today", "Yesterday", "Tomorrow", else the weekday and date ("Tue, Dec 15"), with the year when it isn't the current one.** The label is a button that opens a graphical date picker (popover). Previous Day, Next Day and the Today button (on other days) stay. **A horizontal swipe on the day bar** changes day on iOS; the list itself gets no swipe, so swipe-to-delete and the back gesture are untouched. The label rule lives in HealthCore. The Mac keeps ⌘[, ⌘] and ⇧⌘T and gets the same label. Reasoning: the reviewer's recommendation; a swipe on the list would fight swipe-to-delete. |
| **User.** Can a logged food's meal and date be changed while editing it? | **Yes.** The logged-food editor (the iPhone and compact iPad sheet, and the Log inspector on the Mac and regular-width iPad) gets Meal and Date fields. A change moves the entry only through `FoodEntry.move` (via `Meal.moveIn`, or `Meal.paste(_:moving:intoNewMealAt:…)` for a new meal), keeping `createdAt`, bumping the Health sync version and deleting an emptied source meal. It joins a meal of that type on the target day, or a new meal stored together with the entry (never an empty one), in one undoable change. It shares its implementation with Move To. |
| **(Coordinator)** Where does Move To appear, and what does it list (A8)? | **In a logged food's context menu on iPhone, iPad and the Mac, and in the Mac's Food menu.** It lists the day's other meals, saved and empty, in the Log's order, labelled by meal name, with the time added when two meals share a name. Choosing one moves the food (or the selected foods) through the Log's existing move path: `Meal.moveIn` into a saved meal, `Meal.paste(_:moving:intoNewMealAt:…)` into an empty one, one undoable change named "Move". Cut, Copy and Paste stay. The menu title is "Move To" (title case, `docs/ui-text.md` rule 2). Reasoning: iOS has no drag in the Log (issue #192), so it needs this. Once the user asked for meal changes in the editor, the Mac needs a menu-bar command for them anyway (next row), so Move To is on every platform. |
| **(Coordinator)** What is the Mac menu command for moving a food? | **Food > Move To, the same list as the context menu.** In the menu bar, the item each meal type's shortcut lands on carries ⌃⌘1 Breakfast, ⌃⌘2 Lunch, ⌃⌘3 Dinner, ⌃⌘4 Snack: the day's latest saved meal of that type, else that type's empty meal (the same rule as the editor's Meal field). A second meal of a type is listed without a shortcut, and the selected foods' own meal is disabled. Changing the date on the Mac is the inspector's Date field, or the existing Cut (⌘X), Next Day or Previous Day (⌘], ⌘[) and Paste (⌘V), so no new date command is added. Reasoning: shortcuts keyed by meal type mean the same thing on every day, unlike shortcuts by position in a list that changes. ⌃⌘ with a digit is unused in the app (⌘1–⌘n are sections, ⌥⌘1… Trends' ranges); the implementer confirms no clash in the built app. |
| **(Coordinator)** Is the time editable in the logged-food editor too? | **No.** A food has no time of its own: it takes its meal's. Changing the time there would mean moving the whole meal or splitting it, which Edit Meal… already covers for the meal. When a change creates a new meal, its time is the source meal's time of day on the target day if the meal type is unchanged, otherwise what the Log's empty meal of that type would get on that day (`EmptyMeals.time(for:on:now:timeZone:)`: the current minute on today, the type's typical time on other days). |
| **(Coordinator)** What if the target day has two meals of the chosen type? | **The food joins the latest of them**, as Log Again, Siri and the Log's empty meals already do (`EmptyMeals.savedMeal`). To pick a specific one, use Move To, which lists every meal with its time. If the chosen type and day are the food's own meal's, nothing changes, even if that meal isn't the latest of its type. |
| **(Coordinator)** What does the Log do after the editor moves a food to another day? | **It follows the food to that day** (and keeps it selected where rows are selectable), as the inspector already does when Edit Meal moves the selected meal to another day (`followingSelectedMeal`). On iPhone the sheet closes on Save and the Log shows the target day, so the food doesn't silently vanish. |
| **(Coordinator)** What does the Log's + do (A14)? | **A menu: "Add Food to ‹Meal›" first, "New Meal…" second**, the reviewer's recommendation. The meal is the one for the current hour (`MealType.default(forHour:)`): the day's latest saved meal of that type, else that type's empty meal (the same rule as a meal reminder, `EmptyMeals.savedMeal`). It applies on any day shown. On the Mac, the toolbar + is the same menu, and the File menu gains "Add Food to ‹Meal›…" with a keyboard shortcut (⇧⌘A proposed; the implementer confirms it clashes with nothing in the built app's menus). New Meal keeps ⌘N. The Log tip still points at +, with its text updated. Reasoning: Add Food is the frequent action and New Meal the rare one; a menu keeps both one level deep without a second toolbar button. Low rework: four UI tests tap `add-meal`, and a shared helper absorbs the extra tap. |
| **(Coordinator)** Does A14 include the reviewer's (a) and (b) (New Meal going straight on to Add Food; a time-only picker when the day is fixed)? | **No.** They aren't what the user asked about here, and they change the Meal form, not the day view. They become a follow-up issue, together with A10 (empty meals showing the live clock time). |
| **(Coordinator)** Which larger-text and VoiceOver fixes are in (A18)? | **The three the finding names**: the Log Again banner stacks its text above its buttons when they don't fit (`ViewThatFits`); a meal header puts its energy under the name and time at accessibility sizes; star buttons name their food for VoiceOver ("Add Banana to Favourites", "Remove Banana from Favourites"), with the visible menu-bar titles unchanged. Plus one evidence test: the Log, Add Food and the amount screen at an accessibility text size. Only the screenshots touch Add Food and the amount screen: plans 68 and 70 own their layout. |
| **(Coordinator)** Are A10, A19 or other findings in scope? | **No.** A10 (empty meals showing the clock time) goes to the follow-up issue. A19 (banner wording "Added to today's…") and A1 to A4, A9, A11 to A13, A15 to A17, A20 belong to plans 68 and 70 or to other issues. |
| **Refinement (auto-resolved).** Does the new day-and-type move reuse Siri's `SpokenLogTarget` and `FoodEntry.move(to:)`? | **No, but it shares `FoodEntry.move`.** `SpokenLogTarget.make` times a new meal at the current time for the hour's type and at Siri's usual times otherwise (12:30, 18:30), while the Log's empty meals use `EmptyMeals` (12:00, 18:00, and the current minute on today). The editor is part of the Log, so its new meals follow the Log's rule. Both end in the same `FoodEntry.move`, so `createdAt`, the sync version bump and the emptied-meal deletion stay in one place. |
| **Refinement (auto-resolved).** What are the undo action names? | **"Move"** for Move To, the ⌃⌘ shortcuts, and an editor change that moves the food (matching `LogView.transfer`). An inspector change that only alters the amount keeps "Change Amount" (`LogInspector.swift`). A sheet Save that changes both amount and meal or date is one change named "Move". |
| **Refinement (auto-resolved).** Can the Log go to future days, so "Tomorrow" is needed? | **Yes.** Next Day has no limit in `DayNavigationBar` and `DayCommands`, so the label rule names tomorrow too. |
| **Refinement (auto-resolved).** How does the Log follow a food the inspector moved to another day? | **Through the same flag the meal inspector sets** (`followingSelectedMeal` in `LogView`, set before `day` changes so `onChange(of: day)` keeps the selection). The entry inspector reports the destination day back to `LogView`, which sets the flag, changes `day` and selects the moved entry. |
| **Refinement (assumption).** Does Today (after plan 69) also get the compact summary or the + menu? | **No.** Today already has its calorie summary on top (plan 69) and its own add controls. The compact line and the + menu are the Log's. Shared meal-list changes (order, Move To, header wrapping) do reach Today, because they live in the shared component. |
| **(Coordinator)** Is backwards compatibility needed? | **Nothing beyond the project's usual rules.** No schema change, no backup change, no stored setting. Ordering, labels and menus are computed. |

## Executive Summary

The Log is where people record food, but it hides what they most need while doing it. It shows no daily total or calories left, labels today as "Dec 16, 2026", lists a 3 pm snack under a 6 pm dinner, makes moving a food on iPhone a four-step Cut and Paste, and puts New Meal, a rare action, on the only toolbar button. This plan fixes those in the Log's day view, adds the user's request to change a logged food's meal and date while editing it, plus the larger-text and VoiceOver gaps the review found there.

It adds a one-line calorie summary under the day bar, reusing plan 69's summary component and HealthCore's remaining-calories rules, so the Log and Today never disagree. The day bar reads "Today", "Yesterday" or "Tue, Dec 15", opens a date picker, and changes day with a swipe on iOS. Meals are ordered by time through one new HealthCore rule, with empty meals at their type's usual time. A Move To submenu (context menus everywhere, and the Mac's Food menu with ⌃⌘1–⌃⌘4) moves logged foods through the existing `Meal.moveIn` path in one undoable change. At the user's request, the logged-food editor also gains Meal and Date fields that move the food through the same path. The + becomes a menu with Add Food first and New Meal second, mirrored by a File menu command with a shortcut on the Mac.

Plan 69 moves today's full log onto Today using components shared with the Log, so this plan is built on top of that and waits for it to merge. Changes to the shared meal list (ordering, Move To, header wrapping) then show on both Today and the Log. That's what the user wants: one log, edited the same way wherever it appears.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| The Log shows per-meal energy only (A5). | A compact line under the day bar: eaten and left, eaten and over, or eaten only, for the day shown. | Calories left is the number people need while logging; they switch to Today for it. |
| The day bar shows a date ("Dec 16, 2026") in a compact date picker; only the missing Today button says it's today (A6). | "Today", "Yesterday", "Tomorrow" or "Tue, Dec 15"; the label opens a date picker; a swipe on the bar changes day on iOS. | "Is this today?" should be answered by reading, not by noticing a missing button. |
| Meals sort by type (Breakfast, Lunch, Dinner, Snack), then time (A7). | Saved meals sort by time; empty meals sit at their type's typical time (or their set time). Rule in HealthCore. | A 3 pm snack belongs above a 6 pm dinner. User decision. |
| Moving a food on iPhone is Cut, then another meal's ⋯, then Paste; no drag (A8, issue #192). | A Move To submenu in the food's context menu on iPhone and iPad lists the day's other meals. | Moving a mis-logged food should be one obvious step. |
| The toolbar + is New Meal (A14). | The + is a menu: Add Food to the meal for the current hour, then New Meal…. The Mac gets a matching File menu command with a shortcut. | Add Food is the frequent action. |
| The logged-food editor changes only the amount. | It also has Meal and Date fields; a change moves the food into that day's meal of that type, or a new one, in one undoable change. | User request: fix a food logged to the wrong meal or day where you're already editing it. |
| The Log Again banner is a fixed `HStack`; meal headers are one `HStack`; star buttons read "Add to Favourites" (A18). | The banner stacks when it doesn't fit; headers wrap energy below at accessibility sizes; stars name the food. An evidence test covers the Log, Add Food and the amount screen at an accessibility size. | Larger text and VoiceOver users hit clipping and unnamed controls. |

### Background

- Code at `a40ac8c`: `HealthTracker/Log/LogView.swift` (`LogView`, `DayMealsList` with its `meals` sort at lines 782–789, `MealSection` header at 975–1001, entry context menu at 1023–1031, `LogAgainBanner` at 1287–1311, the toolbar's New Meal at 87–93), `HealthTracker/Log/DayNavigation.swift` (`DayNavigationBar`, `DayCommands`), `HealthTracker/Log/EmptyMeal.swift`, HealthCore's `Daily/EmptyMeals.swift` (`typicalTime`, `missingTypes`, `savedMeal`, `time`) and `Daily/DailyCalculations.swift` (`MealType`, `RemainingCalories.display`), HealthStore's `DaySummary.load` and `QuickLogging.swift` (`Meal.moveIn`, `Meal.paste`), `HealthTracker/Foods/Favorites.swift` (`FavoriteButton`), `HealthTracker/App/NewItemCommands.swift`, `HealthTracker/Onboarding/ScreenTips.swift` (`LogTip`).
- The Log already moves foods in `LogView.transfer(_:moving:into:)`, shared by Paste and Mac drops. It handles saved and empty targets, keeps moved foods' `createdAt`, names the undo "Move", and moves a selection on an empty meal to the stored meal. Move To calls it; it adds no new write path.
- Plan 69 (Today shows today's full log, branch `feat/plan-69-today-log`, not merged when this plan was written) extracts the Log's meal list and a calorie summary into components that Today and the Log share. The names below ("shared meal list", "calorie summary") stand for whatever plan 69 calls them. If plan 69 merges without a component this plan expects, the task that needs it adds it in the shared place rather than a Log-only copy.
- Plans 68 (amount units) and 70 (faster Add Food) change `EntryForm` and the amount screen. This plan touches those screens only through the new evidence test's screenshots and the star button's VoiceOver label in `Favorites.swift`.
- On iOS 27 nothing inside the Log's `List` receives a drop (issue #192), which is why Move To is the iOS route.

## Architectural Approach

```mermaid
flowchart TD
    P69[Plan 69: shared meal list + calorie summary] --> LV[LogView]
    subgraph HealthCore
      ORD[EmptyMeals: meal order rule]
      LBL[LoggedDay label rule]
      MT[Move To targets and labels]
      RC[RemainingCalories / summary wording]
    end
    ORD --> ML[Shared meal list]
    MT --> ML
    RC --> SUM[Compact calorie summary]
    LBL --> BAR[Day bar]
    LV --> BAR
    LV --> SUM
    LV --> ML
    LV --> PLUS[+ menu: Add Food to Meal, New Meal]
    PLUS --> CMD[File menu: Add Food to Meal… with shortcut]
    ML -->|Move To| TR[LogView.transfer -> Meal.moveIn / Meal.paste]
    ED[Logged-food editor: Meal, Date] --> MV[HealthStore move helper -> FoodEntry.move]
    CMD2[Food > Move To, ⌃⌘1-4] --> MV
    MDR[HealthCore: destination for day + type] --> MV
```

### Meal order rule (A7)

**Objective**: Order a day's meals by time in one tested HealthCore rule, used by the shared meal list on the Log and on Today.

Add a function to HealthCore's `EmptyMeals` that takes the day's saved meals (identifier, type, time) and its empty meals (identifier, type, optional set time) and returns them in display order. A saved meal sorts by its time. An empty meal sorts by its set time if it has one, otherwise its type's typical time on that day (never the live clock). At equal times, saved meals come before empty ones, then `MealType.allCases` order, then a stable identifier order. `DayMealsList.meals` (or plan 69's shared equivalent) calls it instead of sorting by type. Linux tests cover: a 15:00 Snack before an 18:00 Dinner; two saved meals of one type at different times; empty meals among saved ones; an empty meal with a set time; today (clock-following empty meals don't move); and a day with a daylight-saving change (typical times through `EmptyMeals.time(_:on:in:)`). Update `EmptyMeals`' doc comment, which says empty meals come "in `MealType.allCases` order", where it no longer holds for display.

### Day label and day bar (A6)

**Objective**: Say which day is shown in words people read at a glance, and make changing day easy on iPhone.

Add a HealthCore rule that names a `LoggedDay` relative to today: today, yesterday, tomorrow, or a date with the weekday, with the year only when it differs from today's. It returns a value the app formats (or a formatted string via Foundation's date formatting, which HealthCore may use), tested on Linux in a fixed locale and time zone. `DayNavigationBar` replaces its compact `DatePicker` with a button showing that label, which opens a popover with a graphical `DatePicker`; choosing a date closes it. Previous Day, Next Day and the Today button stay. On iOS, a horizontal drag on the bar (past a threshold) goes to the previous or next day; the list has no new gesture. The label button's VoiceOver label includes the full date ("Today, Wednesday, December 16"), so "Today" isn't the only thing read. The Mac shows the same label and popover; ⌘[, ⌘] and ⇧⌘T are unchanged. The popover's presentation state follows the issue #34 rule if it is presented from a toolbar context.

### Compact calorie summary (A5)

**Objective**: Show calories eaten and left for the day shown, without leaving the Log.

Under the day bar, inside the same top inset so it stays visible while scrolling, show one line from `DaySummary.load(day:)` for the Log's day: "‹eaten› eaten · ‹left› left", "‹eaten› eaten · ‹over› over" or "‹eaten› eaten" with no goal. Amounts come from `EnergyUnit.format` (kcal or kJ). Left and over come from `RemainingCalories.display`, so the figure matches Today's Calories Remaining for the same day. The sentence is one localised string per case (`docs/ui-text.md` rule 14); if it isn't already in HealthCore from plan 69, the choice of case lives there with Linux tests. Reuse plan 69's calorie summary component with a compact style rather than writing a second view, and reuse its way of reloading when the store changes, so the line updates after a log, undo, delete or sync. VoiceOver reads it as one element. At accessibility sizes it may wrap to two lines; it never truncates the numbers.

### Move To (A8)

**Objective**: Move a logged food to another meal in one step on iPhone and iPad.

Add a HealthCore rule (beside `LogClipboardRule` in `QuickLogging`) that, given the day's meals in display order and the chosen foods' meals, returns the Move To targets and their labels: every meal of the day except the one all chosen foods are already in, labelled by meal name, with the time appended when two targets share a name. In the shared meal list's entry context menu (compact list) and the selectable list's context menu, on every platform, add a "Move To" submenu listing those targets. On the Mac, add the same submenu to the Food menu through a focused value for the window's Log selection, with ⌃⌘1–⌃⌘4 on the item each meal type's shortcut lands on (see "Meal and Date in the logged-food editor"). Choosing one calls `LogView.transfer(_:moving: true, into:)`, which writes through `Meal.moveIn` or `Meal.paste(_:moving:intoNewMealAt:…)` in one `ModelContext.edit(undoManager:)` change named "Move". A move into an empty meal stores it with the moved foods, exactly as a cut-and-paste does today. Foods already in the target stay put. If a meal is deleted (another window, sync) while the menu is open, nothing is moved into it. Each target item gets an accessibility identifier for UI tests.

### Meal and Date in the logged-food editor (user request)

**Objective**: Let a food logged to the wrong meal or day be fixed while editing it, through the same move as Move To.

Add a HealthCore rule that, given a target day and meal type, the day's saved meals of that type, the source meal (type, time) and now, picks the destination: the source meal itself when type and day are unchanged (no move); else the latest saved meal of that type on that day; else a new meal at the source meal's time of day on the target day (type unchanged, through `PasteRule.timestamp`) or at `EmptyMeals.time(for:on:now:timeZone:)` (type changed). Add a HealthStore helper built on `FoodEntry.move` that applies it to one or more entries: it moves them into the chosen meal with `Meal.moveIn`, or creates the meal with them through `Meal.paste(_:moving: true, intoNewMealAt:…)`, so no empty meal is ever stored, and returns the destination. It is tested in the macOS job against an in-memory store: same day new type, other day same type, two meals of a type (joins the latest), the emptied source meal deleted, `createdAt` kept and Health sync version bumped. The Food menu's ⌃⌘1–⌃⌘4 shortcuts call the same helper for the shown day.

`EntryAmountEditor` (iPhone and compact iPad sheet) gets a Meal picker (the four types) and a date-only `DatePicker` above the amount; Save applies the amount and the move in one `ModelContext.edit(undoManager:)` change, and does nothing when nothing changed. `EntryInspector` (Mac and regular-width iPad) gets the same two fields; each change applies at once as one undoable change, like the inspector's other fields. After a move to another day the Log follows the food there and keeps it selected, through the same mechanism as `followingSelectedMeal`. Every write goes through the HealthStore helper; no view sets `entry.meal`. Edit Amount… keeps its name in menus (it opens the same editor); the sheet's title stays the food's name. Field labels are "Meal" and "Date" (glossary terms in `docs/ui-text.md`).

### The + menu and Add Food command (A14)

**Objective**: Put the frequent action first on the Log's toolbar and give the Mac a matching command.

Replace the toolbar's New Meal button with a `Menu` labelled "Add" (plus icon) holding "Add Food to ‹Meal›" and "New Meal…". The meal is worked out in one place for both the toolbar and the Mac command: on the day shown, the type for the current hour (`MealType.default(forHour:)`), then the day's latest saved meal of that type, else that type's empty meal (`EmptyMeals.savedMeal`, as the meal reminder path in `LogView` does). Add Food opens `EntryForm` for it (`.addEntry` or `.addToEmptyMeal`). New Meal… opens the Meal form, as + does now. On the Mac, add "Add Food to ‹Meal›…" to the File menu after New Meal, through the window's focused value so it acts on the focused window's Log (disabled elsewhere), with a keyboard shortcut (⇧⌘A proposed; confirm no clash in the built app). New Meal keeps ⌘N. The `LogTip` stays on the + menu, with its message updated to describe it under `docs/ui-text.md`. The menu keeps `add-meal` on New Meal… and gives the menu and Add Food their own identifiers; the four UI tests that tap `add-meal` go through one helper. The sheet's presentation keeps `.observes(sheet == nil)` (issue #34).

### Larger text and VoiceOver (A18)

**Objective**: Keep the Log usable at accessibility text sizes and with VoiceOver.

`LogAgainBanner` puts its content in `ViewThatFits`: the current row when it fits, otherwise the message above the buttons, in a rounded rectangle rather than a capsule. The meal header (saved and empty; in plan 69's shared list) keeps one row normally and, at accessibility sizes, puts the energy under the name and time, with the Meal Actions menu staying reachable. `FavoriteButton` gets an accessibility label naming the food ("Add Banana to Favourites", "Remove Banana from Favourites") as one localised string; `Favorites.title(for:)` stays as it is for the Food menu. Add an evidence test (`testEvidence…`) that launches once at an accessibility text size (`-UIPreferredContentSizeCategoryName`) with realistic seeded data and screenshots the Log (with the summary and a banner), Add Food and the amount screen, switching colour scheme in place with `setAppearance(_:in:)`.

### Tests and CI map

**Objective**: Gate the new behaviour and keep test selection accurate.

HealthCore Linux tests cover the order rule, the day label rule, the Move To target rule and the summary wording. HealthStore tests (macOS job) cover the new move helper. UI gate tests (in the Log's existing classes, or a new `LogDayTests` class added to the `log` group in `.github/scripts/ui-test-selection.sh`) cover: changing a logged food's meal and date in the iPhone sheet (the Log follows it; undo restores it); the same in the Mac inspector; Food > Move To with ⌃⌘2 on the Mac; the summary line's text after logging a food; the day label reading Today, then Yesterday after Previous Day; a 15:00 snack listed above an 18:00 dinner; Move To moving a food on iPhone, and undo putting it back; the + menu's Add Food opening Add Food for the expected meal; and on the Mac, the File menu command and its shortcut. Evidence tests capture the screens listed under Self Validation.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Plan 69's components differ from what this plan expects**: names, or where the summary and meal list live.
    - **Mitigation**: implement only after plan 69 merges; the first task reads the merged code and maps each step onto it. Missing pieces go into the shared component, never a Log-only copy.
- **A swipe on the day bar fights the date-picker button or the navigation back gesture**.
    - **Mitigation**: only a horizontal drag past a threshold changes day; taps still open the popover. The list gets no gesture. Verified in a screen recording on iPhone.
- **A `Menu` in the toolbar changes how UI tests and the Log tip find the + on iOS and macOS**.
    - **Mitigation**: stable identifiers on the menu and its items, one test helper, and the tip anchored on the menu.
- **⇧⌘A clashes with a command in the built app's menus**.
    - **Mitigation**: check every menu on the Mac VM; pick another free shortcut if it clashes and record the choice in the PR.
</details>

<details>
<summary>Implementation Risks</summary>

- **Time ordering confuses today's empty meals, which show the clock but sort by typical time** (an empty "Dinner · 12:33 PM" sitting below a saved 3 pm snack).
    - **Mitigation**: accepted for this plan; A10 (show only the name for an empty meal without a set time) removes the oddity and is filed as a follow-up issue.
- **Overlap with plans 68 and 70 in `EntryForm` and `Favorites.swift`**.
    - **Mitigation**: this plan only adds an accessibility label to `FavoriteButton` and screenshots those screens; rebase on whichever merges first.
</details>

<details>
<summary>Quality Risks</summary>

- **App code can't be built on Linux**.
    - **Mitigation**: rules are in HealthCore with Linux tests; the app is checked on the Mac VMs (`packages`, `build`, `ios --changed`, `macos --changed`) and by CI, and the PR says what wasn't checked.
</details>

## Success Criteria

### Primary Success Criteria

1. The Log shows one summary line under the day bar for the day shown, matching Today's Calories Remaining for today, and updating after a log, delete or undo.
2. The day bar reads "Today", "Yesterday", "Tomorrow" or "Tue, Dec 15" (year added for other years); the label opens a date picker; a swipe on the bar changes day on iPhone.
3. Saved meals are listed by time (a 15:00 snack above an 18:00 dinner); empty meals sit at their type's typical time or set time; the order rule is in HealthCore with Linux tests.
4. On iPhone, iPad and the Mac, a logged food's context menu has Move To, listing the day's other meals; choosing one moves the food in one undoable "Move" change through `Meal.moveIn` or `Meal.paste(_:moving:intoNewMealAt:…)`.
5. The logged-food editor (iPhone sheet, Log inspector) has Meal and Date fields; a change moves the food through `FoodEntry.move` into the target day's latest meal of that type or a new meal stored with it, keeps `createdAt`, bumps the Health sync version, deletes an emptied source meal, and is one undoable change; the Log follows the food to its new day. The Mac's Food > Move To has ⌃⌘1–⌃⌘4.
6. The Log's + is a menu with "Add Food to ‹Meal›" first and "New Meal…" second; the Mac has a File menu "Add Food to ‹Meal›…" command with a keyboard shortcut acting on the focused window.
7. The Log Again banner and meal headers don't clip at accessibility sizes; star buttons name their food for VoiceOver.
8. `swift test` passes in `Packages/HealthCore`; CI passes with no build warnings; the UI test map covers any new class.
9. Screenshots of every changed screen on iPhone and Mac (light and dark, and an accessibility text size on iPhone), and recordings of the swipe and Move To flows, are in the PR, and each changed screen meets the Demo Readiness checklist in `POST_EXECUTION.md`.

## Self Validation

1. Run `cd Packages/HealthCore && swift test` and confirm the new order, day label, Move To target and summary wording tests pass.
2. Run `scripts/mac-vm/run.sh packages`, then `build`, then `ios --changed` and `macos --changed`. If `run.sh` exits 75, mark the PR ready and let CI run them.
3. Run `.github/scripts/ui-test-selection.sh --check` and confirm no warning for changed paths.
4. From the evidence tests' `ui-media` artifact (`gh run download <run-id> -n ui-media`), look at each screenshot and confirm, with realistic seeded foods and meals:
   - iPhone and Mac Log on today with a goal: "‹n› kcal eaten · ‹n› kcal left"; a day over the goal showing "over"; a day with no goal showing eaten only.
   - The day bar on today ("Today"), yesterday ("Yesterday") and an older day ("Tue, Dec 15" style), and the date picker popover open.
   - A day with a 15:00 snack listed above an 18:00 dinner, and empty meals in their typical-time places.
   - The iPhone context menu with Move To open, and the Log after the move.
   - The iPhone Edit Amount sheet and the Mac inspector showing the Meal and Date fields, and the Log on the target day after a food was moved there.
   - The Mac Food menu with Move To open, showing ⌃⌘1–⌃⌘4.
   - The + menu open on iPhone and Mac, and the Mac File menu showing Add Food with its shortcut.
   - The Log (with a Log Again banner), Add Food and the amount screen at an accessibility text size, light and dark: nothing clipped or overlapping.
5. Capture screen recordings (XCUITest) of swiping the day bar between days, of Move To followed by undo, and of changing a food's meal and date in the iPhone sheet, and watch them.
6. On the Mac VM, open each menu and confirm the new shortcut appears once and clashes with nothing; with two windows on different days, confirm Add Food and Move-related undo act on the focused window only.
7. Add the `ui-evidence` label once the code is final, re-run CI for iPad screenshots of the Log in regular width (selectable list with Move To), then remove the label.
8. Embed the screenshots and recordings in the PR body per "Pull Request UI Evidence" in `POST_EXECUTION.md` and verify every attachment URL returns HTTP 200.

## Documentation

- `CLAUDE.md`: extend the empty-meals line to say the Log's meal order rule lives in HealthCore's `EmptyMeals` (saved meals by time, empty meals at their typical or set time), and the Re-logging line to name Move To and the new HealthStore helper for changing a food's meal and day (built on `FoodEntry.move`) as the ways to move entries besides `Meal.moveIn`. Record no new shortcut exception: the new Mac command has one.
- `README.md`: if it describes the Log's toolbar, day navigation or moving foods, update those sentences (the + menu, the day label and swipe, Move To on iPhone and iPad).
- `docs/ui-text.md`: add "Move To" to the glossary if the implementer finds the wording needs a recorded rule; otherwise no change.
- No backup or schema documentation changes.

## Resource Requirements

### Development Skills

SwiftData and HealthStore helpers (tested in the macOS job), SwiftUI on iOS and macOS (menus, popovers, context menus, gestures, Dynamic Type, accessibility), Swift Testing on Linux for HealthCore, XCUITest for gate and evidence tests.

### Technical Infrastructure

Linux VM for HealthCore tests; the Mac VMs (`scripts/mac-vm/run.sh`) and GitHub Actions CI for app builds and UI tests. No new dependency.

## Integration Strategy

Implement after plan 69 merges, on a fresh branch from `main`. The meal order, Move To and header changes go into plan 69's shared meal list, so they appear on Today as well as the Log; the compact summary reuses plan 69's calorie summary. Rebase over plans 68 and 70 if they merge first; plan 68 rewrites the amount screen that `EntryAmountEditor` wraps, so the Meal and Date fields sit outside the amount form's own rows. One PR for the plan, opened as a draft, marked ready once the Mac VM runs pass.

## Notes

- Follow-up issue #312 (filed with this plan): A14 (a) and (b), New Meal going straight on to Add Food and a time-only picker when the day is fixed, and A10, empty meals showing the live clock time and "0 kcal".
- Line numbers above are from `a40ac8c`; plan 69 will move this code.

### Change Log

- 2026-12-16: Plan created autonomously from the user's decisions (A7, plan 69 fit) and coordinator judgements (A5, A6, A8, A14, A18).
- 2026-12-16: Folded in the user's request to change a logged food's meal and date in the editor; Move To now on every platform, with Food > Move To and ⌃⌘1–⌃⌘4 on the Mac.
- 2026-12-16: Refined autonomously (st-refine-plan): recorded why the editor's move doesn't reuse Siri's target rule, the undo action names, "Tomorrow" in the day label, how the Log follows a moved food, and that the compact summary and + menu stay on the Log only.
- 2026-12-16: Generated 8 tasks and the execution blueprint (st-generate-tasks).

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

Every task starts only after plan 69 has merged to `main`.

### Dependency Diagram

```mermaid
graph TD
    001[Task 01: HealthCore rules] --> 002[Task 02: HealthStore move helper]
    001 --> 003[Task 03: Day bar, summary, order]
    001 --> 004[Task 04: Move To and Food menu]
    002 --> 004
    002 --> 005[Task 05: Editor Meal and Date]
    006[Task 06: + menu and Add Food command]
    007[Task 07: Larger text and VoiceOver]
    003 --> 008[Task 08: Evidence, map, docs]
    004 --> 008
    005 --> 008
    006 --> 008
    007 --> 008
```

### ✅ Phase 1: Rules and independent UI
**Parallel Tasks:**
- ✔️ Task 01: HealthCore rules for the day view and moving foods
- ✔️ Task 06: The Log's + menu and File > Add Food to ‹Meal›…
- ✔️ Task 07: Larger text and VoiceOver fixes in the Log

### ✅ Phase 2: Store helper and day view
**Parallel Tasks:**
- ✔️ Task 02: HealthStore move helper (depends on: 01)
- ✔️ Task 03: Day bar label and swipe, compact summary, meals by time (depends on: 01)

### ✅ Phase 3: Moving foods
**Parallel Tasks:**
- ✔️ Task 04: Move To submenu and Food > Move To with ⌃⌘1–4 (depends on: 01, 02)
- ✔️ Task 05: Meal and Date fields in the logged-food editor (depends on: 02)

### ✅ Phase 4: Evidence and documentation
**Parallel Tasks:**
- ✔️ Task 08: Evidence tests, test map and documentation (depends on: 03, 04, 05, 06, 07)

### Post-phase Actions

Tasks 03–07 all edit the Log's views; when run in parallel, they rebase on each other before the phase gate.

### Execution Summary
- Total Phases: 4
- Total Tasks: 8

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-17

### Results

All eight tasks are done, in one pass on a branch from `origin/main` after plan 69 (#329) merged.

- **HealthCore** (Linux tests in `LogDayViewTests`): `EmptyMeals.displayOrder` (saved meals by time, empty ones at their set or typical time), `DayLabel`, `CalorieSummaryLine`, `MoveToRule` and `MealDestinationRule`. `LogClipboardRule.logOrder` now orders by meal time too, so copies paste in the Log's order.
- **HealthStore**: `FoodEntry.move(_:toDay:mealType:now:timeZone:in:)`, built on `FoodEntry.move`, tested in `QuickLoggingTests.movingToADayAndMealType`.
- **Log**: the day bar's label button with a calendar popover and an iOS swipe; the summary line (`DayCalorieSummaryLine`, on plan 69's `DaySummaryReader`); meals by time in the shared list (Today too); Move To in both lists' context menus and the Mac's Food menu (⌃⌘1–4); Meal and Date fields in `EntryAmountEditor` and `EntryInspector`; the + menu and File > Add Food to ‹Meal›… (⇧⌘A); meal headers that wrap at accessibility sizes; star buttons that name their food.
- **Tests and docs**: `LogDayTests` (gate and evidence tests) in the `log` map group; `chooseFromLogAddMenu` in `UITestSupport`; updated markers in four classes and the empty-meal order in `EmptyMealsTests`; a Mac scroll in `TodayTests.onScreen`. CLAUDE.md and README updated.

### Noteworthy Events

- Review gate JSON line (verbatim):
  `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I didn't create `strikethroo-readiness.txt`. Claude Code wants your approval before a shell command writes a file in this workspace, and the command was stopped at that check.\n\nThis is the command I tried to run:\n\n```\nprintf 'strikethroo-readiness:bc57f39d-fd5e-4c2b-bd07-0869fdfca960\\n' > strikethroo-readiness.txt\n```\n\nIf you approve that write, I'll run it again and check the file's bytes to confirm the content matches exactly, ending in a single `\\n`. You can also run the command yourself. codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. ..."}`
- Independent review (a fresh general-purpose subagent over `git diff origin/main...HEAD`). Fixed:
  1. The Mac inspector's Date field moved the food on every digit or arrow press: it now moves on Return, focus loss, or after a second without change (as Edit Meal's time), and reports focus so ⌘C/⌘V stay with the field.
  2. The inspector's Meal and Date went stale when the meal's type or day changed elsewhere: they now follow the meal's ID, type and day.
  3. The + menu and File > Add Food could open Add Food for a meal deleted since the menu was drawn: the meal is worked out when chosen.
  4. The sheet's Save rewrote an unchanged amount shown in other units: it now uses `isSameAmount`, as the inspector does.
  5. The day bar's swipe used `.gesture`, which the buttons inside would win: now `.simultaneousGesture`.
  6. Add Food and Move To's shortcut picked different empty meals of a type (last vs first): both take the first in the Log's order. A food moved off Today by the inspector is deselected. Move To (and ⌃⌘1–4) is withheld while a sheet is open.
  Not changed: the editor's destination ignores unsaved meals (window state the store can't see), recorded in issue #332.
- Meals by time moved Today's empty Dinner below Snack, off the bottom of the Mac window in `TodayTests.testLogDinnerFromToday`, which clicks without scrolling; `onScreen` now scrolls on the Mac.
- Decision: Food > Move To's ⌃⌘1–4 call the same `transfer` as the context menu, on the item `MoveToRule` marks, rather than the editor's `FoodEntry.move(_:toDay:…)`. That way, the shortcut always does what its menu item says, including moving a food out of an earlier meal of the same type.

### Necessary follow-ups

- Issue #332: a UI test for the day bar swipe, the iPhone sheet's Date field and iOS undo of Move To, and unsaved meals as Meal-field destinations.
- Issue #312 (A10 and New Meal drafts) stays open; plan 69 already fixed A10.
- The `LogDayTests` line in `ui-test-durations.txt` is an estimate until the next refresh.
- Plan 70 (#330) merged during CI. Its shared `ActionBanner` already stacks at larger text, so this plan's `LogAgainBanner` change was dropped in the merge. Add Food now stays open after a log, so `LogDayTests` closes it with `saveAndCloseAddFood`, and `AddFoodTests.openNewMeal` uses the + menu.
