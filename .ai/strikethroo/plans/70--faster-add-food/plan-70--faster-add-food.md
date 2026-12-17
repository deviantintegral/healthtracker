---
id: 70
summary: "Make Add Food faster for multi-food meals: stay open after a log with a Logged/Undo banner, one-tap logging from Recent and Favourites, the destination meal and day in the title, detail lines on every row, a clear search scope (Search All Foods, My Foods and Reference Foods sections), a search progress row, New Food and Quick Calories when nothing matches, an alert when logging fails, and an Undo banner after deleting a logged food"
created: 2026-12-16
---

# Plan: Faster Add Food

## Original Work Order

> Write Strikethroo plan 70, "Faster Add Food". Source: UX findings A1, A2, A3, A4, A9, A13, A15 and A20 from the 2026-12-16 UX review of daily logging on iPhone (reviewed against `origin/main` at `a40ac8c`; code in `HealthTracker/Log/EntryForm.swift`, `HealthTracker/Log/LogView.swift`, HealthCore `QuickLogging`).
>
> The findings, condensed:
>
> - **A1 (high).** "I had oats, yogurt, a banana and coffee. I have to open Add Food four times." The sheet closes after each food (`EntryForm.log` always calls `dismiss()`).
> - **A2 (high).** "My usual coffee is right there with '1 mug · 45 kcal', but I still have to open it and press Save." Favourites and Recent need two more taps for an amount the user never changes. The watch already logs `Food.suggestedAmount` in one tap.
> - **A3 (high).** "I tapped + on Lunch, or a Lunch reminder. Is this going into Lunch? Today?" The sheet is titled only "Add Food"; on a past day there's no hint which day it logs to.
> - **A4 (high).** "I searched, it's not there, and the only offer is Scan Food. I'm at a restaurant with no label." No way to type a food in, and no way to log just a calorie number. Plan 23 recorded the owner's 2026-12-04 choice not to offer New Food here.
> - **A9 (med).** "I swiped and it's gone." Deleting a logged food is immediate, with no visible undo on iPhone. Suggested: reuse the `LogAgainBanner` pattern ("Deleted Banana" + Undo).
> - **A13 (med).** "Favourites don't tell me anything." Recent rows show the last amount and energy; Favourites and All Foods rows show only a name.
> - **A15 (med).** "I typed a search and the sheet went blank." No progress indicator while the reference search runs.
> - **A20 (low).** If creating the entry fails, the sheet closes and nothing is logged, with no message. A reminder tap also replaces any sheet already open.
>
> User decisions (2026-12-16):
> - A1: Add Food stays open after logging a food, returning to the list with a confirmation ("Logged Oats"); Done closes it.
> - A2: One-tap logging from Recent and Favourites rows via a quick-log button on the row, logging the row's suggested amount at once with an Undo banner; tapping the row still opens the amount screen.
> - A4: the no-results view offers New Food prefilled with the search text and a quick calories-only entry, plus Scan Food. This reverses archived plan 23's 2026-12-04 decision.
> - Later the same day: quick calories became its own plan, 83 (model, entry points, Siri). Plan 70 keeps only the no-results view's "Quick Calories" button, which opens plan 83's form, and lists plan 83 as a dependency. Don't design the model here.
>
> User feedback added the same day: "Search foods should say search all foods otherwise it seems like you are just searching the small list. Actually that is confusing in itself, we need distinguish that somehow?" Coordinator's design: the search prompt says "Search All Foods"; before typing, the short lists end with a line making the scope explicit (with a count from the catalogue); results come in labelled sections, the user's own foods then the bundled foods, each bundled row showing its source. Plan 75 (Foods tab) gets the same rule for its search; keep the shared pieces in one component. Plan 67's finding A21 may add ranking and a header to own matches: coordinate, don't duplicate.
>
> Judge A3, A9, A13, A15 and A20 as Coordinator. Mac rules apply (menu commands and shortcuts, undo, multiple windows). Plans 68 (amount screen units) and 69 (Today shows today's log; shared meal-list component) are in progress on other branches: note dependencies and avoid overlapping scope.

## Plan Clarifications

Rows marked **User** are the owner's answers (2026-12-16). Rows marked **Coordinator** were decided while planning, from those answers, CLAUDE.md and `docs/ui-text.md`; the reason is given so the owner can check them.

| Question | Answer |
| --- | --- |
| A1: close Add Food after a log, or keep it open? | **User:** stays open. After the amount screen's Save, it returns to the list and shows a confirmation ("Logged Oats"). Done closes it. |
| A1: what does the confirmation look like, and does it offer Undo? | **Coordinator:** the same banner as A2's one-tap log: "Logged Oats" with an Undo button and a dismiss button, at the bottom of the sheet. One banner for both kinds of log keeps the sheet predictable, and Undo is the cheapest fix for a wrong pick. Each log is its own undoable edit, so Undo removes only the latest one. |
| A1: what does the toolbar's leading button say? | **Coordinator:** "Cancel" until something is logged in this sheet, then "Done". Cancel after a log would suggest the log is thrown away. Both stay `.cancellationAction`, so Escape closes the sheet on the Mac. |
| A1: what happens to the search text after a log? | **Coordinator:** it's cleared and the list returns to Favourites, Recent and All Foods. The next food of a meal is usually a different one, and these sections are where one-tap logging lives. |
| A1: does Today's Add Food (an empty meal) stay open too? | **Coordinator:** yes, the same `EntryForm` everywhere. After the first food saves an empty meal, later logs in the same sheet go to the meal that log created, so a sheet never makes two meals (see the refinement row below on meals added with +). |
| A2: one-tap logging without review? | **User:** yes, from Recent and Favourites rows only, via a quick-log button on the row, logging the row's suggested amount at once with an Undo banner. Tapping the row itself still opens the amount screen. |
| A2: which amount does the quick-log button log, and when is it shown? | **Coordinator:** `Food.suggestedAmount` (HealthCore's `AmountPrefill.initialAmount`: last amount if it still scales, else the label's serving, else 100 g or 100 ml), the same amount the row's detail line shows (A13) and the amount screen would open at. The button is left out when there's no amount that scales. Never-logged favourites get the button too: their row shows the amount it would log. |
| A2: how does the button read? | **Coordinator:** an icon-only `plus.circle` button, with the VoiceOver label "Log 1 mug of Coffee" (amount display text, then the food name) and the identifier `entry-quick-log-<food name>`. The undo action name is "Log Food". |
| A2/A1: Mac menu command for the quick-log button and Done? | **Coordinator:** no new menu item. The buttons act on one row of a modal dialog, like the dialog's own Save and Cancel, which have none; Done has Escape, Undo is Edit > Undo (⌘Z, through the window's undo manager this sheet already uses), and the quick-log buttons are reachable with Full Keyboard Access. Record this in CLAUDE.md as an exception to the shortcut rule, as plan 40 did for File > Share Recipe…. Adding a menu item later would be additive, so this is low rework risk. |
| A3: show where Add Food logs to? | **Coordinator:** yes. Keep the title "Add Food" (glossary) and add a navigation subtitle from `EntryDestination`: the meal's type, a middle dot and the day: "Lunch · Today", "Dinner · Yesterday", "Breakfast · Tue, Dec 15". The text rule lives in HealthCore (`QuickLogging`) so it's tested on Linux. On macOS the sheet has no navigation bar subtitle, so the same text is the list's first, non-selectable caption row. |
| A4: New Food in Add Food? | **User:** yes, reversing plan 23's 2026-12-04 decision ("Should Add Food also offer New Food? No"). The no-results view offers New Food prefilled with the search text, Quick Calories, and Scan Food. |
| A4: what does New Food do after Save? | **Coordinator:** as a scan does: the food is saved in its own undoable edit ("New Food", through the same insert `NewFoodSheet` uses), then the amount screen opens for it. Cancelling the amount screen keeps the food, as with a scan. Nothing is auto-saved: the user fills the label and taps Save. The "No Foods" state offers New Food too, with an empty name. |
| A4: quick calories? | **User (revised 2026-12-16):** quick calories is plan 83. Plan 70 adds only the no-results view's "Quick Calories" button, which opens plan 83's quick-calories form for the same destination. If plan 83 hasn't landed when plan 70 runs, plan 70 ships without the button and plan 83 adds it (see Dependencies). |
| A9: undo after deleting a logged food? | **Coordinator:** yes, on iPhone and iPad: after a swipe-delete or context-menu Delete in the Log, a banner "Deleted Banana" (or "Deleted 2 Foods") with Undo and dismiss. Not on the Mac, which shows Edit > Undo Delete and has no swipe. Deleting a meal keeps its confirmation dialog and gets no banner. |
| A9: one banner component or two? | **Coordinator:** one. `LogAgainBanner` becomes a general banner (message, symbol, one action button, dismiss) used by Log Again ("Show Today"), the Log's delete ("Undo") and Add Food ("Undo"). It keeps `LogAgainBanner`'s rule of never timing out (it has a button; VoiceOver and Switch Control users need the time). A later plan for UX finding D1 (undo banners on every iOS delete) can reuse it. |
| A9/A2: what if the user does something else before tapping Undo? | **Coordinator:** the banner's Undo must only ever undo its own change. The banner hides as soon as its undo manager records, undoes or redoes anything after the banner's change, so a stale Undo can't revert a different edit. |
| A13: detail lines on every row? | **Coordinator:** yes. Favourites, Recent and All Foods rows (and own-food rows in a search) show "Brand · amount · energy" for `suggestedAmount`, leaving out what's unknown; recipes keep their "Recipe" prefix. Recent rows show the same `suggestedAmount` (usually the last amount, converted to grams or millilitres as the amount screen shows it), so a row's text always matches what one tap or Save would log. |
| A13: leave favourites out of Recent? | **Coordinator:** no, out of scope. The finding marks it optional; removing them changes plan 06's recents rule (HealthCore `RecentFoods`), which the watch's search also uses. The repeat stays. |
| A15: show progress while searching? | **Coordinator:** yes: a "Searching Reference Foods…" row with a `ProgressView` while `referenceResults.isCurrent(for:)` is false for the current text. The no-results view stays held back until the search finishes, as now. |
| A20: a failed log? | **Coordinator:** stay on the amount screen and show an alert: "Couldn’t Log This Food" with "Try again." and OK. A failed one-tap log shows the same alert on the list. A20's second half (a reminder tap replacing an open sheet) is a `LogView` change outside Add Food: tracked as issue #310. |
| Refinement: does a second log in the same sheet find the meal the first log created? | **Auto-resolved (codebase):** not always. `EmptyMeal.savedMeal(in:)` returns `nil` for a meal added with + (`.added` IDs are "always their own"), so a second log would insert a second meal. `EntryForm` keeps the meal its first log created in its own state and logs later foods into it while it's live; if Undo deleted it, the next log falls back to the empty meal (inserting it again). `.slot` empty meals still also use `savedMeal(in:)`, which covers a meal saved meanwhile in another window. |
| Refinement: Undo of the first log in a meal added with + | **Auto-resolved (codebase):** unchanged behaviour. `LogView`'s `onLogged` drops the added empty meal after the first log, so undoing that log removes the meal and its note from the Log, exactly as Edit > Undo does today. Not changed by this plan. |
| Refinement: cost of a detail line on every row | **Assumption:** `Food.suggestedAmount` reads the food's entries (`lastLoggedAmount`). Recent rows already have the last amount from `recentHistory`, so they use `AmountPrefill.initialAmount(lastAmount:basis:servingSizes:)` with it (the same value, without the fetch). Favourites and All Foods rows use `suggestedAmount`; `List` builds rows lazily, so only visible rows pay. If the Mac VM shows the list scrolling slowly with the sample data, compute the last amounts for the sheet once from `recentHistory` instead and fall back to the label default for older foods, recording it in the PR. |
| Refinement: does the Log's delete banner cover every iOS delete of logged foods? | **Auto-resolved (codebase):** yes. Swipe-to-delete, the entry context menu's Delete and the multi-selection Delete all go through `LogActions.delete` → `LogView.delete(_:)`, where the banner is shown. Mac's Delete key (`onDeleteCommand`) goes there too, but the banner is iOS-only. |
| Search scope: is it clear what Add Food's search covers? | **User (2026-12-16):** no. "Search Foods" reads as searching the short list on screen; the scope needs distinguishing. |
| Search scope: the search field's prompt? | **Coordinator:** "Search All Foods" in Add Food. Added to the `docs/ui-text.md` glossary as the prompt of a search that covers My Foods and Reference Foods. The same prompt and the pieces below live in one shared component (`HealthTracker/Foods/`), which plan 75 uses for the Foods tab's search. Add Ingredient's search keeps its prompt in this plan (not asked; plan 75 or a follow-up can adopt the component). |
| Search scope: what tells the user before they type? | **Coordinator:** the last section of the unsearched list gets a footer: "Search to find any of your foods and 12,000+ Reference Foods from Health Canada, USDA and UK data." The count is the bundled catalogue's size, rounded down by a HealthCore rule (12,345 → "12,000+"; under 1,000 the exact number); while the catalogue is still loading, the footer leaves the number out ("…and Reference Foods from…"). Loading the catalogue when the sheet opens is off the main thread (`ReferenceSearch.catalogue()`) and also makes the first search faster (A15). |
| Search scope: the bundled foods' name? | **Coordinator:** keep the glossary's existing "Reference Foods" (it already rules out "database foods"); no new name. Results keep the existing "Reference Foods" section and its per-row source tag (Canada, USDA Foundation, …), which `ReferenceFoodRow` already shows. |
| Search scope: the user's own foods? | **Coordinator:** own matches in a search get a "My Foods" section header (glossary term), above Reference Foods. The unsearched list's "All Foods" section is renamed "My Foods", so "All" only ever means everything searchable; its row identifiers stay (`entry-food-…`). Plan 67 (A21) may rank own matches and add the same header: whichever plan lands second keeps one header and one ordering, taking plan 67's ranking. |
| Backwards compatibility? | **Coordinator:** not needed: no stored data, schema, backup format or Health record changes. UI tests that assumed the sheet closes after Save are updated. |

## Executive Summary

Logging a meal of four foods today costs four trips through Add Food: open, pick, Save, sheet closes. This plan makes Add Food the place where a whole meal is logged. After a log it stays open, returns to the list and says what it logged, with Undo. Recent and Favourites rows get a quick-log button that logs the amount the row shows in one tap. Every row shows that amount and its energy, the sheet says which meal and day it logs to, a search shows progress while Reference Foods load, and when nothing matches the user can type a New Food (named from the search) or log Quick Calories, as well as scan.

The approach keeps every write on existing paths. A log is still one `ModelContext.edit(undoManager:)` per food through `FoodEntry.make`, extracted into one HealthStore helper so the full log and the one-tap log share it and the macOS package job tests it. No schema, backup or Health sync change is needed. The Log's Log Again banner becomes a general banner with one action, reused for Add Food's Undo and for an Undo after deleting a logged food on iPhone, the most common way to lose a food by accident.

Plan 68 (amount screen units) and plan 69 (Today shows the full log through a shared meal-list component) touch neighbouring code. This plan stays out of the amount screen's fields and the meal list's layout, and says which plan adapts when both land.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| Add Food closes after every Save. | It returns to the list with "Logged Oats" and Undo; the leading button becomes Done. | A1: a meal of several foods takes one sheet, not one per food. |
| Logging a recent or favourite food is row, amount screen, Save. | A quick-log button on Recent and Favourites rows logs the row's amount in one tap, with Undo. | A2: the amount usually never changes. |
| The sheet says only "Add Food". | Subtitle "Lunch · Today" (a caption row on the Mac). | A3: users can't tell which meal or day they're logging to. |
| Favourites and All Foods rows show only a name. | Every own-food row shows "Brand · amount · energy" for the amount it would log. | A13: rows tell the user what one tap does. |
| A search with no own matches shows a blank list until Reference Foods load. | A "Searching Reference Foods…" progress row. | A15: a blank sheet looks broken. |
| No results offers only Scan Food. | No results offers New Food (named from the search), Quick Calories (plan 83) and Scan Food; No Foods offers New Food and Scan Food. | A4: a food with no label can't be logged. |
| The search prompt says "Search Foods", own matches have no header, and the unsearched list's last section is "All Foods" though it holds only the user's foods. | Prompt "Search All Foods", a footer saying what a search covers (with the catalogue's size), a "My Foods" header on own matches and on the unsearched list's last section, then "Reference Foods". | User feedback: the search looks like it filters only the short list. |
| A failed log closes the sheet silently. | The sheet stays and an alert says the food wasn't logged. | A20: silent data loss. |
| A swipe-delete in the Log has no visible undo on iPhone. | "Deleted Banana" banner with Undo. | A9: undo is shake-only on iPhone. |
| `LogAgainBanner` is specific to Log Again. | One banner view with a message, an action and dismiss, used three ways. | Consistency, and reuse by later undo work (finding D1). |

### Background

- `EntryForm` (`HealthTracker/Log/EntryForm.swift`) is presented from `LogView` (`.addEntry`, `.addToEmptyMeal`) and `TodayView` (empty meals). Its `log(amount:food:)` inserts the entry (and an empty meal's `Meal`) in one edit, calls `onLogged`, then always dismisses. `LogView` uses `onLogged` to drop the empty meal from `addedMeals`; that must still happen once, on the first log.
- `Food.suggestedAmount` and `Food.recents` live in HealthStore's `QuickLogging.swift`; their rules (`AmountPrefill`, `RecentFoods`) are in HealthCore's `QuickLogging/QuickLogging.swift`. The watch's one-tap logging (`WatchLogging.swift`) is the precedent for logging `suggestedAmount` directly.
- Plan 23 (archive) made Scan Food the action of Add Food's empty states and chose not to offer New Food there; the user reversed that on 2026-12-16. Its `isCurrent(for:)` guard for the no-results view stays.
- `RecipeEditor`'s Add Ingredient picker already offers New Food in its empty state (`ingredient-new-food`): the pattern to follow.
- `NewFoodSheet` (`Foods/FoodsView.swift`) saves a new plain food by inserting `draft.makeFood()` in one edit; plain new foods are inserted directly because no recipe contains them yet (CLAUDE.md, recipe import rule).
- Food-less entries already exist (an entry whose food was deleted keeps its snapshot), which plan 83 may build on; this plan doesn't depend on that.
- `docs/ui-text.md`: "Log" is the verb for recording food ("Logged Oats", "Log 1 mug of Coffee"); "Add Food" stays the dialog's name.
- Many UI tests tap `entry-save` and expect the Log afterwards (AddFoodTests, AmountTests, BarcodeTests, DuplicateFoodTests, EmptyMealsTests, InspectorTests, LoggingFlowTests, QuickLoggingTests, ReferenceFoodsTests, ReminderTests, TodayTests). Those reaching Add Food must now close it with Done. (`RecipeTests` and `RecipeImportTests` use `entry-save` in the recipe editor's amount screen, which is unchanged.)

### Dependencies and Overlaps

- **Plan 83 (Quick Calories): dependency for one button only.** Plan 70 adds a "Quick Calories" button (`entry-no-results-quick-calories`) to the no-results view that presents plan 83's form for the same `EntryDestination`, and returns to the list with the same banner after it logs. If plan 83's form isn't on `main` when plan 70 executes, plan 70 leaves the button out and records in its PR that plan 83 adds it; nothing else in plan 70 waits for 83.
- **Plan 68 (amount screen units).** Plan 68 rewrites `AmountFields`/`AmountForm` (units, presets, default unit) and the amount display text. Plan 70 doesn't touch those fields. It changes only what happens after the amount screen's Save (return to the list instead of dismissing; the failure alert), and reads the amount and its text through `suggestedAmount` and `EntryAmount.displayText`, so the rows pick up plan 68's text and default unit when it lands. Whichever merges second resolves conflicts in `EntryForm.swift`; if plan 68 changes how `suggestedAmount` is chosen (last used unit), the quick-log button follows automatically. The finding A19 ("Log" instead of "Save" on the amount screen) is left to plan 68 or a later amount-screen plan.
- **Plan 69 (Today shows today's log).** Plan 69 replaces Today's meal list with the Log's components and may change how Today presents Add Food. Plan 70's Add Food changes live inside `EntryForm`, so they apply wherever it's presented. The delete banner (A9) is wired in `LogView`'s delete action; if plan 69's shared meal list lands first, plan 70 wires the banner through it so Today gets it too; if plan 70 lands first, plan 69 carries it over. Neither plan changes the other's layout.
- **Plan 67 (search ranking).** Ranking own matches in a search (finding A21) stays with plan 67 or a follow-up; plan 70 adds the "My Foods" header, detail lines and the progress row. If plan 67 also adds a header, whichever lands second keeps one.
- **Plan 75 (Foods tab).** Uses plan 70's shared search-scope component (prompt, scope footer, My Foods section) for the Foods search. If plan 75 lands first with its own version, plan 70 reuses that one instead of adding a second.

## Architectural Approach

```mermaid
flowchart TD
    List[Add Food list<br/>subtitle: Lunch · Today] -->|tap row| Amount[Amount screen]
    List -->|quick-log button| Log
    Amount -->|Save| Log[FoodEntry.log helper<br/>one undoable edit]
    List -->|no results: New Food| NewFood[FoodForm prefilled] -->|Save food| Amount
    List -->|no results: Quick Calories| QC[Plan 83 form] --> Log83[Plan 83 write]
    List -->|no results: Scan Food| Scan[ScanFoodSheet] --> Amount
    Log -->|ok| Banner[List + banner: Logged Oats · Undo]
    Log83 --> Banner
    Log -->|fails| Alert[Alert, stay on screen]
    Banner -->|Done| Close[Sheet closes]
    Delete[Log swipe-delete, iOS] --> DelBanner[Banner: Deleted Banana · Undo]
```

### Shared logging helper (HealthStore)

**Objective**: One write path for the full log and the one-tap log, testable on the macOS package job.

Move the body of `EntryForm.log(amount:food:)` into a HealthStore helper on `FoodEntry` that, given a food, an amount and a destination (an existing meal, or an empty meal's type, day, time and note), makes the entry with `FoodEntry.make`, finds or inserts the meal (reusing the meal the same sheet's earlier log created, passed in by the app while it's live), inserts the entry and returns it, or throws when the amount doesn't scale, before inserting anything. The app calls it inside `modelContext.edit(undoManager:)` and sets the action name "Log Food". `EmptyMeal` is app UI state, so the helper takes plain values; the app keeps the `savedMeal(in:)` lookup or passes the found meal. Reference foods still go through `ReferenceFoodStore.food(for:in:)` inside the same edit. HealthStore tests cover logging into a saved meal, into a new meal, a second log reusing the meal the first one created, a second log after that meal was deleted (a new meal again), and a non-scaling amount leaving nothing behind.

### Add Food stays open, with the banner

**Objective**: A1 and A20.

After a successful log from the amount screen, `EntryForm` pops back to the list (clears `chosenFood`/`chosenReference`), clears the search, marks that something was logged (Cancel becomes Done), calls `onLogged` once (first log only) and shows the banner "Logged <food name>" with Undo. On failure it stays on the amount screen and shows the alert. The banner sits at the bottom of the list as on the Log, posts a VoiceOver announcement, and is replaced by the next log's banner. Its Undo calls the passed-in window undo manager's `undo()` and hides; if that undo deleted the meal this sheet created, the next log inserts the empty meal again (the sheet checks its remembered meal is still live, see Plan Clarifications). Dismiss hides it. Done closes the sheet.

### General banner and its undo guard

**Objective**: One component for Log Again, Add Food and the Log's delete.

Turn `LogAgainBanner` into a shared view (message, system image, action title and identifier, action, dismiss), keeping its layout, material, never-timing-out rule and identifiers for Log Again (`log-again-confirmation`, `log-again-show-today`, `log-again-dismiss`). New uses get their own identifiers (`add-food-logged`, `add-food-undo`, `log-deleted`, `log-deleted-undo`, and matching dismiss identifiers). The message text for each use comes from one place: "Logged Oats", "Deleted Banana" or "Deleted 2 Foods" (plural through the string catalogue), following `docs/ui-text.md`. An Undo banner observes its undo manager and hides when any further undo group closes, or any undo or redo happens, after its own change.

### One-tap logging and row detail lines

**Objective**: A2 and A13.

Each own-food row computes its amount once (Recent rows from their last amount, others from `suggestedAmount`; see Plan Clarifications) and shows "Brand · amount · energy" (Recipe first for a recipe). Recent and Favourites rows add the trailing quick-log button before the star when the amount exists; tapping it calls the shared helper with that amount, then shows the banner, or the alert on failure. The row's main button still opens the amount screen. The energy maths stays `ServingScaler` as today. The button's hit area is at least 44 points.

### Destination subtitle

**Objective**: A3.

A HealthCore function in `QuickLogging` turns a meal type and a logged day relative to today into "Lunch · Today", "Dinner · Yesterday" or "Breakfast · Tue, Dec 15" (localised day text; the year added outside the current year), tested on Linux. `EntryForm` derives the type and day from `EntryDestination` and shows it with `.navigationSubtitle` on iOS and as a caption row on macOS.

### Search scope

**Objective**: Make clear that Add Food's search covers My Foods and Reference Foods (user feedback; see Plan Clarifications).

A shared component in `HealthTracker/Foods/` provides the "Search All Foods" prompt, the scope footer text and the "My Foods" section, for Add Food now and plan 75's Foods search later. HealthCore gets the count-rounding rule (with the other Add Food text rules, Linux-tested). Add Food loads the catalogue's size off the main thread when it opens and shows the footer on the unsearched list's last section (now "My Foods"); in a search, own matches sit under "My Foods", then the existing "Reference Foods" section with its source tags. The No Foods state is unchanged by this part.

### Search progress and no-results actions

**Objective**: A15 and A4.

While searching and the reference results aren't current for the text, the list shows a progress row ("Searching Reference Foods…", `entry-searching`). The no-results view offers New Food (`entry-no-results-new-food`), Quick Calories (plan 83; `entry-no-results-quick-calories`) and Scan Food (unchanged identifier); its description text is updated to match ("Check the spelling or try a new search, or add the food yourself."). The No Foods view offers New Food (`entry-empty-new-food`) beside Scan Food, and its text no longer sends the user to Foods. New Food presents `FoodForm` titled "New Food" with the trimmed search text as the name; its Save inserts the food in its own edit ("New Food"), then opens the amount screen for it, as a scan does. All presentations from the list go through the one existing `.sheet` modifier (an enum of what's presented replaces the `scanning` Bool), with `.observes(...)` kept (issue #34).

### Undo after deleting a logged food (iOS)

**Objective**: A9.

`LogView.delete(_:)` (used by swipe-to-delete and the context menu's Delete) sets the action name "Delete Food" and, on iOS only, shows the banner "Deleted <name>" or "Deleted N Foods" with Undo, replacing a Log Again banner if one is showing. It shares the Log's single banner slot, so the existing overlay shows whichever is newest. Changing day hides it, as it hides the Log Again banner today.

### Tests

**Objective**: Gate behaviour on both platforms and capture evidence.

- HealthCore tests: the destination text (today, yesterday, earlier this year, another year) and the catalogue count rounding (below 1,000, exact thousands, above).
- HealthStore tests (macOS job): the shared logging helper as above.
- UI gate tests in `AddFoodTests`: logging two foods in one sheet opened from a meal added with + (one meal results) (amount screen, then the list's banner, then a quick-log), the banner's Undo removing only the last entry, Cancel becoming Done, the subtitle, New Food from no results reaching the amount screen with the search text as the name, the progress row or results appearing for a search, and the search scope (the prompt, the footer on the unsearched list, and "My Foods" then "Reference Foods" headers in a search). A Log test (in `QuickLoggingTests` or `LoggingFlowTests`) for swipe-delete then Undo on iOS. Every existing test that saves in Add Food closes it with Done, through one shared helper in `UITestSupport.swift`.
- Evidence: one `testEvidence…` in `AddFoodTests` per seed capturing the list with the subtitle and a banner, the no-results view, and the Log's delete banner, in light and dark with `setAppearance(_:in:)`, on iOS and macOS (the delete banner iOS only), plus one at an accessibility text size for the banner and rows. A screen recording of logging three foods in one sheet for the PR.
- No new UI test class, so `.github/scripts/ui-test-selection.sh` needs no new entry (`HealthTracker/Log/` already maps to these classes).

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Banner Undo reverting the wrong change**: the window undo manager is shared with the Log and other sheets.
    - **Mitigation**: the banner hides on any later undo group, undo or redo; a HealthStore-level test isn't possible for this, so a UI test does an edit after a log and checks the banner is gone.
- **macOS sheet and undo manager**: a sheet's own undo manager may not be the window's.
    - **Mitigation**: keep passing the presenting window's `undoManager` into `EntryForm` (as today) and use it for both the edits and the banner.
- **Popping back from the amount screen while a save runs**: popping and showing a banner in the same update could animate oddly or lose focus on macOS.
    - **Mitigation**: pop first, then show the banner on the next update; check on the Mac VM and in the screen recording.
- **A second meal from one sheet**: a meal added with + isn't found by `savedMeal(in:)`, so naive repeat logging would make two meals.
    - **Mitigation**: the sheet remembers the meal its first log created; HealthStore tests and an AddFoodTests case log twice into a +-added meal and check one meal results.
- **One sheet modifier on macOS**: New Food, Scan Food and Quick Calories all present from the list.
    - **Mitigation**: one `.sheet(item:)` with an enum, as the code comment there requires.

</details>

<details>
<summary>Implementation Risks</summary>

- **Many UI tests assume the sheet closes**: about 11 classes tap `entry-save` in Add Food.
    - **Mitigation**: one shared helper that taps Done, applied everywhere; run `ios --changed` and `macos --changed` on a Mac VM before marking ready.
- **Conflicts with plans 68 and 69**: both touch neighbouring files.
    - **Mitigation**: scope is kept out of `AmountFields`/`AmountForm` fields and the meal-list layout; whichever lands second merges `origin/main` and resolves (see Dependencies).
- **Plan 83 not landed**: the Quick Calories button would have nothing to open.
    - **Mitigation**: ship without the button and hand it to plan 83, recorded in the PR.

</details>

<details>
<summary>Quality Risks</summary>

- **Accidental one-tap logs**: a stray tap logs a food.
    - **Mitigation**: only on rows that show the amount, a distinct button (not the row), and an Undo banner that stays until acted on.
- **Larger text**: a banner and rows with a second button may truncate.
    - **Mitigation**: the banner stacks its text and buttons with `ViewThatFits` at large sizes; an accessibility-size evidence screenshot checks it.

</details>

## Success Criteria

### Primary Success Criteria

1. Logging two foods from one Add Food sheet (one from the amount screen, one from a Recent row's quick-log button) leaves both in the destination meal, with the sheet still open showing "Logged <name>" and Done; Done closes it.
2. The banner's Undo removes only the latest log; after another edit the banner is gone.
3. Add Food shows "Meal · Day" for its destination on iOS and macOS.
4. Every own-food row shows the amount and energy it would log; Recent and Favourites rows have a quick-log button labelled "Log <amount> of <name>" for VoiceOver.
5. The search field reads "Search All Foods"; the unsearched list's footer says a search covers your foods and the Reference Foods (with a count); a search shows "My Foods" then "Reference Foods" sections.
6. A search shows "Searching Reference Foods…" until results are current; no results offers New Food (named from the search, going on to the amount screen), Quick Calories (when plan 83 is on `main`) and Scan Food.
7. A failed log keeps the screen open with an alert.
8. On iPhone, deleting a logged food in the Log shows "Deleted <name>" with Undo, which restores it.
9. Log Again's banner looks and behaves as before.
10. `swift test` in `Packages/HealthCore` passes; HealthStore, iOS and macOS CI pass with no build warnings.
11. Screenshots of every changed screen (iOS and macOS, light and dark, one accessibility size) and a screen recording of a three-food meal are in the PR, meeting the Demo Readiness checklist in `POST_EXECUTION.md`.

## Self Validation

1. Run `swift test` in `Packages/HealthCore` on Linux and confirm the destination-text tests pass.
2. Run `scripts/mac-vm/run.sh packages` and confirm the HealthStore logging-helper tests pass (exit 75 means no VM: push and rely on CI).
3. Run `scripts/mac-vm/run.sh build` and confirm no build warnings on macOS and iOS.
4. Run `scripts/mac-vm/run.sh ios --changed` and `scripts/mac-vm/run.sh macos --changed`; confirm the new AddFoodTests and the delete-undo test pass, and that every existing class that logs through Add Food still passes.
5. Open the XCUITest attachments from the evidence test and check: the subtitle reads e.g. "Lunch · Today"; the banner reads "Logged …" with Undo; rows show "amount · energy"; the no-results view shows New Food, Quick Calories (if plan 83 landed) and Scan Food; the search field reads "Search All Foods", the unsearched list ends with the scope footer and a search shows "My Foods" then "Reference Foods"; the Log's delete banner reads "Deleted …"; nothing truncates at the accessibility size; dark mode is legible.
6. Record a simulator screen recording of logging three foods in one sheet (amount screen, quick-log, Undo, quick-log, Done) and confirm the meal ends with the expected foods.
7. Grep `HealthTracker` for `keyboardShortcut` and confirm no shortcut was added or clashes; confirm CLAUDE.md records the Add Food quick-log exception.
8. Add the `ui-evidence` label once the code is final (re-run) to capture iPad screenshots, and remove it after.

## Documentation

- **README "Quick logging"**: Add Food's search covers My Foods and Reference Foods ("Search All Foods"), with My Foods first; Add Food stays open and confirms each log with Undo; the quick-log button on Recent and Favourites; every row shows its amount and energy; the destination subtitle.
- **README "Logging meals"**: New Food and Quick Calories from Add Food's no-results view; Undo after deleting a logged food on iPhone.
- **CLAUDE.md**: record the exception: Add Food's quick-log buttons and Done have no menu command or shortcut, because they act within a modal dialog (Done has Escape; Undo is Edit > Undo). Note that Add Food logs only through the shared HealthStore helper.
- **`docs/ui-text.md`**: add "Search All Foods" (the prompt of a search covering My Foods and Reference Foods), and "Done" (closes a dialog after something was saved in it; not "Close") and the banner wording ("Logged Oats", "Deleted Banana") if the glossary doesn't already cover them.
- No backup format, schema or Health docs change.

## Resource Requirements

### Development Skills

SwiftUI navigation and sheets on iOS and macOS, SwiftData through HealthStore helpers, `UndoManager` notifications, XCUITest with the project's wait helpers, and the project's UI text rules.

### Technical Infrastructure

The Mac VMs (`scripts/mac-vm/run.sh`) and GitHub Actions CI. No new dependency.

## Integration Strategy

Land after or alongside plan 68 and plan 69, merging `origin/main` when either lands first (see Dependencies). The Quick Calories button follows plan 83. A future plan for UX finding D1 (undo banners on every iOS delete) reuses the general banner.

## Notes

- Out of scope: A21 (ranking own matches, plan 67), A19 ("Log" on the amount screen), A18's other larger-text fixes, leaving favourites out of Recent, and A20's reminder half (issue #310).
- Plan 23's 2026-12-04 decision not to offer New Food in Add Food is reversed by the user's 2026-12-16 answer.

### Change Log

- 2026-12-16: Plan created from UX findings A1, A2, A3, A4, A9, A13, A15 and A20, with the user's decisions on A1, A2 and A4 and Coordinator decisions for the rest. Quick calories moved to plan 83 the same day at the user's request; plan 70 keeps only its no-results button.
- 2026-12-16: Refined autonomously (one pass). Found that `EmptyMeal.savedMeal(in:)` doesn't find meals added with +, so the sheet now remembers the meal its first log created; recorded undo of a first log as unchanged; Recent rows reuse their last amount for detail lines; confirmed every iOS delete path reaches the banner; added the matching risk and tests.
- 2026-12-16: Folded in the user's search-scope feedback: "Search All Foods" prompt, a scope footer with the catalogue's rounded size, "My Foods" headers (renaming the unsearched "All Foods" section), the existing "Reference Foods" name kept, and one shared component for plan 75. Coordinated with plan 67's A21.

## Execution Blueprint

**Validation Gates:**
- Reference: `.ai/strikethroo/config/hooks/POST_PHASE.md`

### Dependency Diagram

```mermaid
graph TD
    001[Task 01: HealthCore text rules] --> 005[Task 05: Subtitle, progress, no-results actions]
    001 --> 006[Task 06: Search scope]
    002[Task 02: Shared logging helper] --> 004[Task 04: Stays open, quick-log, detail lines]
    003[Task 03: General banner and delete Undo] --> 004
    004 --> 005
    005 --> 006
    003 --> 007[Task 07: UI tests and evidence]
    004 --> 007
    005 --> 007
    006 --> 007
    004 --> 008[Task 08: Docs]
    005 --> 008
    006 --> 008
```

No circular dependencies.

### ✅ Phase 1: Foundations
**Parallel Tasks:**
- ✔️ Task 01: Add Food text rules in HealthCore (destination, catalogue count)
- ✔️ Task 02: Shared HealthStore logging helper
- ✔️ Task 03: General banner with undo guard, and Undo after deleting a logged food

### ✅ Phase 2: Add Food logging flow
**Parallel Tasks:**
- ✔️ Task 04: Add Food stays open, one-tap logging, row detail lines (depends on: 02, 03)

### ✅ Phase 3: Add Food list
**Parallel Tasks:**
- ✔️ Task 05: Destination subtitle, search progress, New Food and Quick Calories (depends on: 01, 04)

### ✅ Phase 4: Search scope
**Parallel Tasks:**
- ✔️ Task 06: Search All Foods, My Foods and Reference Foods sections (depends on: 01, 05)

### ✅ Phase 5: Tests and docs
**Parallel Tasks:**
- ✔️ Task 07: UI tests and evidence (depends on: 03, 04, 05, 06)
- ✔️ Task 08: README, CLAUDE.md and glossary (depends on: 04, 05, 06)

### Post-phase Actions

Follow `POST_EXECUTION.md`: PR with Summary, Verification (including the **Unverified** list), and Screenshots plus the screen recording; add the `ui-evidence` label once the code is final and remove it after.

### Execution Summary
- Total Phases: 5
- Total Tasks: 8

## Execution Summary

**Status**: ✅ Completed Successfully
**Completed Date**: 2026-12-17

### Results
- HealthCore `AddFoodText` (destination text "Lunch · Today", catalogue count "22,000+"), tested on Linux.
- HealthStore `FoodEntry.log(_:amount:into:orNewMealOf:at:timeZone:note:in:)`, the one write path for Add Food, tested in the package job.
- `ActionBanner` in `HealthTracker/Shared/` (used by Log Again, Add Food and the Log's delete) with `expiresOnUndoChange(of:)`.
- `EntryForm`: stays open after a log with "Logged …" and Undo, Cancel → Done, later logs into the meal the first made, failure alert, quick-log buttons on Recent and Favourites, detail lines on every own-food row, destination subtitle (caption row on macOS), "Searching Reference Foods…" row, New Food from no results and No Foods, one `.sheet(item:)`.
- `FoodSearchScope` (prompt, footer, `MyFoodsSection`) in `HealthTracker/Foods/` for plan 75 to reuse.
- Log: "Deleted …" banner with Undo on iOS and the "Delete Food" undo name.
- UI tests: `saveAndCloseAddFood`/`closeAddFood`/`endSearch` helpers used by every Add Food log; new gate and evidence tests in `AddFoodTests`. README, CLAUDE.md and `docs/ui-text.md` updated.
- Quick Calories (plan 83) is not on `main`, so its no-results button is left out; plan 83 adds it.

### Noteworthy Events
- Review gate JSON line (verbatim): `{"kind":"skipped","reason":"no-reviewer-candidate","detail":"No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code blocked the shell command because writing a file in this workspace through redirection needs your approval, and that approval wasn't given.\n\nThis is the command I tried:\n\n```bash\nprintf 'strikethroo-readiness:f81e365b-01f6-444f-8940-548e9824c45a\\n' > strikethroo-readiness.txt\n```\n\nIf you approve it, I'll run it again and check that the file holds exactly the expected bytes. To skip the prompt in future, you can add a permission rule allowing this kind of write. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH.","action":"continue","codeReview":"Failed; No reviewer performed a certified review. No harness passed the clean-session readiness check; review gate skipped. claude (current harness): Harness exited 0 but did not create the required readiness file with the expected content. stderr: Warning: claude.ai MCP servers blocked by enterprise policy: claude.ai Claude Data, claude.ai Claude Docs, claude.ai Meetings, claude.ai Intuit QuickBooks, claude.ai Google Calendar, claude.ai Slack, claude.ai Zoho CRM, claude.ai Gmail stdout: I couldn't create `strikethroo-readiness.txt`. Claude Code blocked the shell command because writing a file in this workspace through redirection needs your approval, and that approval wasn't given. This is the command I tried: ```bash printf 'strikethroo-readiness:f81e365b-01f6-444f-8940-548e9824c45a\\n' > strikethroo-readiness.txt ``` If you approve it, I'll run it again and check that the file holds exactly the expected bytes. To skip the prompt in future, you can add a permission rule allowing this kind of write. (cached readiness result) codex: Harness executable 'codex' was not found on PATH. cursor: Harness executable 'cursor-agent' was not found on PATH. gemini: Harness executable 'gemini' was not found on PATH. copilot: Harness executable 'copilot' was not found on PATH. opencode: Harness executable 'opencode' was not found on PATH."}`
  The gate was first invoked with an unsupported harness name (`claude-code`), which returned a usage error; the run above is the real gate result. As the implementer brief says, the gate always skips in this environment.
- Independent review (fresh subagent on `git diff origin/main...HEAD`), findings:
  - Fixed: `RecipeTests` still saved Add Food without closing it.
  - Fixed: a sheet opened on an existing meal could make a new meal on every log after that meal was deleted; logs now follow the meal the last log used (`liveModel`, which also follows a meal Undo re-created), for every destination.
  - Fixed: `EntryForm.init(meal:)` read the meal's values on every re-render; they're now read once into `@State`, and only from a live meal.
  - Fixed: the CLAUDE.md exception claimed ⌘Z undoes a log inside Add Food on the Mac; reworded (the banner's Undo, and Edit > Undo once Add Food is closed).
  - Accepted: on iPhone, typing a search opens an undo group and ends the banner. That is the guard working (its Undo would otherwise undo the typing).
  - Ignored: a failed reference-food log keeps the copied food. Pre-existing, and unreachable from the amount screen, which only saves amounts that scale.
- Deviation: the undo guard ends the banner on `NSUndoManagerDidOpenUndoGroup` (plus undo and redo), not on "closes another group". The banner's own group may still be open when it appears, so a close notification can't tell its change from the next one.
- Found on the Mac VM: rows of the same food in Favourites, Recent and My Foods shared IDs in one `List`, so on macOS a Recent row was drawn as a My Foods row (no quick-log button) after a log. Rows are now keyed by section.
- Found on the iOS VM: after a log from a search, iPhone gives the cleared search field its focus back, which hides the toolbar (and Done) until the search ends. Setting `isPresented`/`searchFocused` didn't stop the restore, so this is kept as behaviour (ready to type the next food) and the tests end the search before Done.
- The delete-Undo gate test is in `AddFoodTests` rather than `QuickLoggingTests`/`LoggingFlowTests`, beside the other plan 70 tests and its seed.

### Necessary follow-ups
- Plan 83 adds the Quick Calories button (`entry-no-results-quick-calories`) to Add Food's no-results view.
- A screen recording of a three-food meal comes from the CI `ui-media` artifact (Xcode records each UI test); iPad evidence needs the `ui-evidence` label.

