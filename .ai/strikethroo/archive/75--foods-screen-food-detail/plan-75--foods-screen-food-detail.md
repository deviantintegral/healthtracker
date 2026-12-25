---
id: 75
summary: "Foods on iPhone: tapping a food or recipe opens a read-only detail (nutrition, servings, recipe method) with Edit and Log…, the toolbar becomes Scan Food plus one \"+\" menu with the favourites filter in a filter menu, the empty state gets Scan Food and New Food buttons, search says it searches all foods (My Foods and Reference Foods in labelled sections), Add to My Foods no longer opens Edit Food, and recipe rows wrap as one sentence"
created: 2026-12-16
---

# Plan: Foods Screen and Food Detail

## Original Work Order

> Write Strikethroo plan 75, "Foods screen and food detail", from findings B4, B5, B18, B19 (findings-B-foods.md) and D8, D9-for-Foods (findings-D-crosscutting.md). User decision: detail-first for all foods and recipes — tapping opens a read-only detail (nutrition, servings, recipe method) with Edit and Log… (record as User). Coordinator: Foods toolbar keeps Scan Food plus a "+" menu top-level; empty state gets action buttons; keep names on copy (B18). Mac keeps its toolbar/menus; check iPad/Mac inspector patterns.

The findings, as the UX reviewers wrote them (iPhone, `origin/main` a40ac8c):

- **B4 (High).** The Foods toolbar is a row of mystery icons: a frying pan is New Recipe, a tray with an arrow is Import Recipe, and the star looks like "favourite this" but filters the list. With no foods, the screen explains what to do but has no button. Fix: one "+" menu (New Food, New Recipe, Import Recipe From a Link or Photos…, Import Recipe File…), Scan Food as its own button, the favourites filter in a filter menu or search scope, and Scan Food and New Food buttons in the empty state.
- **B5 (Med-High).** Tapping a food opens Edit Food. To read a recipe's method while cooking I have to open an editor, and I can't log a food from Foods at all. Fix: on compact width, present `FoodInspector` as the detail, with Edit, Favourite and Share Recipe; Edit stays one tap away. Log… from the detail recommended.
- **B18 (Low).** Add to My Foods from a reference food's details opens Edit Food, a second sheet nobody asked for. The copy keeps the database name and shows serving weights such as 46.07 g. Fix: close the sheet and highlight the new food, as the context menu's Add to My Foods does; round displayed serving weights to one decimal. Leave the name alone.
- **B19 (Low).** A recipe row with a photo wraps badly: the summary breaks over two lines and "· ★ 4" floats beside it. Fix: one concatenated `Text` for the subtitle; the rating on the trailing edge or its own line at accessibility sizes.
- **D8 (Medium).** Five unlabelled icons across the top of Foods; at larger sizes iOS moves the last ones into More. Fix: on iPhone, Scan Food plus one "+" menu; keep the Mac toolbar as is.
- **D9, Foods part (Medium).** "No Foods" tells me what to do but doesn't let me do it. Fix: add Scan Food and New Food to its `ContentUnavailableView`. (D9's Weight and Log parts belong to plans 77 and 71.)

Added by the coordinator during planning (2026-12-16), from new user feedback:

> Coordinator: new user feedback (2026-12-16), fold into plan 75 as **User** + **Coordinator**: "Search foods should say search all foods otherwise it seems like you are just searching the small list... we need distinguish that somehow?" Plan 70 (Add Food) adopts: prompt "Search All Foods"; a scope row before typing ("Search 12,000+ foods, including yours and <source>"); results in labelled sections "My Foods" then the database section (one glossary name, e.g. "Reference Foods"/"Food Database"), each database row showing its source. Apply the same rule to the Foods tab's search, sharing plan 70's component (dependency: whichever lands first builds it). Check docs/ui-text.md.

## Plan Clarifications

The user delegated questions to the coordinator for this run. **User** rows are the user's decisions (2026-12-16, live). **Coordinator** rows are the coordinator's judgements from the triage, or this plan's own decisions with their reasons. There are no "Open — needs user" rows.

| Question | Answer |
| --- | --- |
| What happens when a food or recipe is tapped? | **User:** detail-first for every food and every recipe. A tap opens a read-only detail (nutrition, servings, a recipe's method) with Edit and Log…. |
| Which actions stay top-level in the iOS Foods toolbar? | **Coordinator (triage, D8/B4):** Scan Food as its own button (the Foods tip points at it, and it's the main way in), and one "+" menu: New Food, New Recipe, Import Recipe From a Link or Photos…, Import Recipe File…. |
| Does the empty state get buttons? | **Coordinator (triage, D9):** yes, Scan Food and New Food. |
| Should Add to My Foods shorten the database name of the copy (B18)? | **Coordinator (triage):** no. The copy keeps the reference food's name. |
| Does the Mac change? | **Coordinator (brief):** the Mac keeps its toolbar and menus. It already has a read-only detail (the inspector), which gains Log… (below). Double-click and Return keep opening the editor, as Finder opens a file; the inspector is the Mac's read-only view. |
| Where does the favourites filter go once the star leaves the trailing toolbar? | **Coordinator (this plan):** a filter menu at the leading edge, next to Edit, using the system filter symbol (`line.3.horizontal.decrease.circle`, filled while filtering), with a picker of All Foods and Favourites. A search scope was rejected because Foods' scopes would only show while searching, which hides the filter from someone who just wants their favourites. Plan 80 puts the Settings gear on every tab's trailing edge (D4), so keeping the trailing edge to Scan Food and "+" leaves room for it. Easy to move later; not worth holding the plan. |
| iPhone only, or iPad too? | **Coordinator (this plan):** the toolbar change applies to iOS as a whole (iPhone and iPad), as the current toolbar code does (`#if os(iOS)`). One code path, and iPad's toolbar also overflowed into More. The detail is pushed only where there is no inspector (`inspectorAvailable == false`: iPhone, compact iPad). |
| How does the detail appear on iPhone: sheet or push? | **Coordinator (this plan):** pushed onto Foods' navigation stack. It's a browse-then-read hierarchy (as in Contacts or Notes); Back returns to the list with its search and scroll position kept, and Edit and Log… can open their sheets over it. |
| What does a tap do on iPad in regular width? | **Coordinator (this plan):** it selects the food (as now) and shows the inspector if it was hidden, as `showDetails` already does for a reference food. Today a tap with the inspector hidden only highlights the row, which isn't detail-first. |
| Where else does Log… appear? | **Coordinator (this plan):** in the shared detail, so in the iPhone detail and the iPad and Mac inspector; in the Foods context menu for one food (iOS and Mac); and as Food > Log… on the Mac (the Mac rule: every feature gets a menu command and shortcut). |
| What does Log… ask, and where does the food go? | **Coordinator (this plan):** a sheet with the amount form (prefilled like Add Food, from `food.suggestedAmount`) and a Meal picker defaulting to the type the hour suggests (`MealType.default(forHour:)`). It logs to **today**: into the latest meal of that type today, or a new one, through `Meal.spokenTarget` and `FoodEntry.log` (the HealthStore helpers Siri uses, whose rule is HealthCore's `SpokenLogTarget`). No day picker: logging to another day is the Log's job, and plan 71 owns the Log's day view. One undoable change. |
| Log…'s Mac shortcut? | **Coordinator (this plan):** ⌘L, enabled only while Foods has exactly one food or recipe selected and no sheet is open. The app doesn't use ⌘L, and the Mac's default Services shortcuts that the Food menu already avoids (issue #52) are ⇧⌘ ones. The implementer must confirm ⌘L doesn't clash in the Mac VM's menu bar; if it does, use ⌃⌘L and record why in the code comment. |
| Its title? | **Coordinator (this plan):** "Log…" everywhere (button, context menu, menu command). `docs/ui-text.md`: "Log" is the verb for recording a food, and "…" because it opens a form first. The Food menu's own name gives the noun. |
| Should B18's form show 46.07 g as 46.1 g? | **Coordinator (this plan, verified against code):** not in the form. `FoodForm`'s number fields edit the stored value (`NumberField`, up to two decimals), so showing 46.1 would save 46.1, changing a Canadian Nutrient File portion weight, which the project's rules forbid. The detail and inspector show serving weights rounded to at most one decimal (display only). Since Add to My Foods no longer opens the form, the user doesn't meet 46.07 there. The odd serving name ("100 ml slices") comes from the catalogue's portions, which plan 68 is reworking. |
| What does Add to My Foods do from the reference detail sheet (B18)? | **Coordinator (triage, B18):** closes the sheet and selects (highlights) the new copy, as the context menu's Add to My Foods already does through `addToMyFoods`. |
| What's in the detail beyond today's inspector? | **Coordinator (this plan):** a recipe's Method (the user asked for it) and its Source link, and a food's Notes. Today's inspector shows none of them. No barcode, dates or other new rows. |
| Is there Delete in the detail? | **Coordinator (this plan):** no. Swipe, the context menu and edit mode already delete, and plan 72 is adding the confirmation for used foods (B11). Keeping Delete out of this plan avoids two plans changing the delete path. |
| Backwards compatibility? | **Coordinator (this plan):** nothing to keep. No schema, backup or HealthCore format changes. UI tests that tapped a row to edit, or pressed the old toolbar buttons, are updated through shared helpers. |
| Must Foods' search show that it searches more than the user's list? | **User (2026-12-16):** "Search foods should say search all foods otherwise it seems like you are just searching the small list... we need distinguish that somehow?" |
| How, on the Foods tab? | **Coordinator (triage, as plan 70 adopts for Add Food):** the same rule and the same shared component as Add Food. The prompt is "Search All Foods". Before typing, a scope row says what is searched ("Search 12,000+ foods, including yours and Reference Foods from Health Canada, USDA and UK data"). Results come in labelled sections, "My Foods" first, then the reference section, and every reference row shows its source. Whichever of plans 70 and 75 lands first builds the component, and the other reuses it. |
| What is the reference section called? | **Coordinator (this plan, from `docs/ui-text.md`):** "Reference Foods". The glossary already names it and lists "database foods" under Don't use, so "Food Database" is out. The user's own section is "My Foods", also a glossary term. Reference rows already carry a source tag (`ReferenceSourceTag`), so that part is in place. |
| Where does the "12,000+" come from? | **Coordinator (this plan):** from the bundled catalogue's count at run time, rounded down to a round figure by a small HealthCore function (tested on Linux), never typed into the string. The catalogue is regenerated from pins, so a typed number would go stale. If plan 70 has already added the function, reuse it. |
| When does the scope row show on the Foods tab? | **Coordinator (this plan):** on iOS, while the search field is active and still empty, as the first row of the list (the Foods list is full of the user's foods before typing, so the row must sit above them). On the Mac, where a search field has no separate "active" state, the prompt "Search All Foods" is enough and no row is added. |
| Does the recipe editor's ingredient picker change too? | **Coordinator (this plan):** not here. It also says "Search Foods" (`RecipeEditor.swift`), but it belongs to plan 76 (Recipes); the shared component makes it a small follow-up there. |
| Refinement: should Log… be disabled for a food that can't be logged? | **Auto-resolved (refinement, from code):** no. Every recipe has `recipeServings` (it is what marks a recipe), and `AmountForm` disables its Save while `AmountOptions.amount` is `nil`, so a food with no usable amount simply can't be saved there. A second, earlier check would duplicate that rule in the view. |
| Refinement: what happens to a pushed detail when the window gains room for the inspector (iPad Split View resize)? | **Auto-resolved (refinement, from `FoodsView`):** the existing `onChange(of: usesInspector)` also pops the pushed detail, and the food becomes the selection, so the inspector shows it instead. A pushed detail beside an inspector would show the food twice. |
| Refinement: what time does a Log… entry get? | **Auto-resolved (refinement, from `SpokenLogTarget.make`):** the hour's own meal type logs at the current time; another type uses its usual time (breakfast 08:00, lunch 12:30, dinner 18:30, snack 15:00), never later than now; joining an existing meal keeps that meal's time. Nothing new to decide. |
| Refinement: how is Log…'s undo tested? | **Auto-resolved (refinement, from existing tests):** on the Mac with ⌘Z, as `QuickLoggingTests` does. iOS UI tests don't drive undo (it's a shake on iPhone; plan 72 adds the banner), so iOS checks the entry appears and nothing more. |
| Refinement: does Log… apply to reference foods? | **Assumption (refinement):** no. A reference food's detail keeps Add to My Foods; logging it is Add Food's job, which already copies through `ReferenceFoodStore`. Adding it here would widen the plan past B5's "foods and recipes" without a request. |
| Plan number? | **Coordinator:** 75, allocated in the triage's plan map (plans 67 to 69 are on other branches, so the ID script reports 67). |
| Is any of this already done? | **Note (2026-12-22):** plan 87 changed Foods’ search prompt to "Search All Foods" (`FoodSearchScope.prompt`). The scope row and the section headers are still this plan’s. |

## Executive Summary

On iPhone, Foods is the user's library, but today every tap on a food opens its editor, the toolbar is five unlabelled icons, and an empty library gives no button to start with. This plan makes Foods read-first: tapping a food or recipe pushes a read-only detail that shows its photo, servings, nutrition, a recipe's ingredients and method, and has Edit (the existing editors) and Log… (log it to today without leaving Foods). The detail is the inspector's existing view (`FoodInspector`), extended with method, source link, notes and Log…, so iPhone, iPad and Mac show the same thing and the Mac's inspector also gains Log… with a Food > Log… command.

The iOS toolbar shrinks to Scan Food and one "+" menu for every way to add a food or recipe; the favourites filter moves to a labelled filter menu beside Edit, where it no longer looks like "favourite this". The No Foods screen gets Scan Food and New Food buttons. Search says what it covers: the prompt is "Search All Foods", an empty search on iOS says how many foods it reaches, and results come under "My Foods" and "Reference Foods", using the same component as Add Food (plan 70). Two small fixes ride along: Add to My Foods from a reference food's sheet closes the sheet and highlights the copy instead of opening Edit Food, and a recipe row's subtitle wraps as one sentence.

Nothing here touches the schema, the backup or HealthCore rules: logging reuses the HealthStore helpers Siri already uses (`Meal.spokenTarget`, `FoodEntry.log`) inside `ModelContext.edit(undoManager:_:)`, so the target-meal rule stays in HealthCore's `SpokenLogTarget`. The Mac's toolbar and double-click are unchanged.

## Context

### Current State vs Target State

| Current State | Target State | Why? |
| --- | --- | --- |
| iPhone: a tap on a food or recipe opens Edit Food or the recipe editor (`FoodsView.openItem`) | A tap pushes a read-only detail; Edit in its navigation bar opens the same editor | B5, user decision: look first, edit on purpose |
| No way to log a food from Foods | Log… in the detail, the inspector and the context menu; Food > Log… (⌘L) on the Mac | B5; Mac menu-command rule |
| The inspector shows no recipe method, source link or notes | The shared detail shows them | User: "recipe method" while cooking |
| iPad regular: a tap with the inspector hidden only highlights the row | The tap also shows the inspector | Detail-first on iPad too |
| iOS toolbar: favourites star, New Food, Scan Food, New Recipe (frying pan), Import Recipe (tray); overflow into More | Trailing: Scan Food and a "+" menu; leading: Edit and a filter menu | B4, D8 |
| No Foods: text only | Text plus Scan Food and New Food buttons | B4, D9 |
| Reference detail's Add to My Foods opens Edit Food on the copy | It closes the sheet and highlights the copy | B18 |
| Serving weights show as stored (46.07 g) in the inspector | Rounded to at most one decimal in the detail and inspector (display only) | B18, without changing stored CNF values |
| Foods' search prompt is "Search Foods"; while searching, the user's matches have no header and Reference Foods follow | Prompt "Search All Foods", a scope row before typing (iOS), and "My Foods" and "Reference Foods" sections, shared with Add Food | User feedback: search looked like it only filtered the visible list |
| Recipe row subtitle is an `HStack` of separate `Text`s that wrap apart | One `Text` that wraps as a sentence; rating kept readable at accessibility sizes | B19 |
| Mac: toolbar, menus, double-click to edit | Unchanged, except the inspector's Log… and Food > Log… | Coordinator: Mac keeps its toolbar and menus |

### Background

Verified against `origin/main` a40ac8c:

- **Foods list.** `HealthTracker/Foods/FoodsView.swift`. One `sheet(item:)` for every sheet (`FoodSheet`), a rule from macOS where several sheet modifiers don't present reliably. `.observes(sheet == nil)` is required because toolbar buttons set the sheet (CLAUDE.md, issue #34). `usesPrimaryAction` is false on iOS when the inspector is available and the list isn't editing, so a tap selects; elsewhere `openItem` runs (food → `.edit`, scan → review, reference → `showDetails`). The empty state is the first branch of the list's `.overlay`. The toolbar is around lines 247-301.
- **Inspector.** `HealthTracker/Foods/FoodInspector.swift` draws a food or recipe in `InspectorPane` (a grouped `Form`) with an Edit… button at the top, photo, details (favourite, label basis, servings or recipe servings, cooked weight, rating), Logged count, stale-ingredient warning, ingredients and nutrients. It never writes. `ReferenceFoodInspector` and the `ReferenceFoodDetail` sheet live in `ReferenceFoods.swift`. `sectionInspector` (`HealthTracker/Inspector/SectionInspector.swift`) adds no `.inspector` at all where `inspectorAvailable` is false (issue #272).
- **Navigation.** On iOS each tab's section sits in its own `NavigationStack` (`RootView.content`), so Foods can push with `navigationDestination(item:)`.
- **Logging.** The Log's `EntryForm` (`HealthTracker/Log/EntryForm.swift`) picks a food and shows `AmountForm(title:basis:servings:labelNutrients:initial:onSave:)`. `Meal.spokenTarget(meal:day:now:timeZone:in:)` and `FoodEntry.log(_:into:in:)` (`Packages/HealthStore/Sources/HealthStore/SpokenLogging.swift`) choose the meal (latest of that type that day, else new) and insert the entries; the rule is HealthCore's `SpokenLogTarget.make`, tested on Linux. `MealType.default(forHour:)` gives the hour's meal type.
- **Commands.** `FoodCommands` (`HealthTracker/Log/QuickLogCommands.swift`) is the Food menu, driven by focused scene values. Used shortcuts include ⌘D, ⇧⌘D, ⌥⇧⌘R, ⌥⌘L, ⌥⌘K, ⇧⌘R, ⌥⌘R; ⌘L is free.
- **Favourites.** `Favorites.toggle`, `Favorites.title(for:)` and `Favorites.systemImage(for:)` (`HealthTracker/Foods/Favorites.swift`) are undoable and already used by the list's swipe and context menu. `ShareRecipeButton` shares a recipe.
- **UI tests.** Many classes tap `food-row-…` on iPhone expecting the editor, or press `add-food`, `add-recipe`, `import-recipe` and `foods-favorites-filter` by identifier (helpers in `HealthTrackerUITests/UITestSupport.swift`, including `pressToolbarButton`, which already looks in the More menu). `FoodsWeightInspectorTests.testFoodsInspector` covers the iPad and Mac inspector. `.github/scripts/ui-test-selection.sh` maps `HealthTracker/Foods/` to the `$foods` list.
- **Search.** `FoodsView` uses `.searchable(… prompt: "Search Foods")`, lists `filteredFoods` with no section header, then `ReferenceFoodsSection` (header "Reference Foods", footer naming Health Canada, USDA and UK data) from `ReferenceFoods.swift`. `ReferenceFoodRow` already shows a `ReferenceSourceTag`. Add Food (`EntryForm`) and the recipe ingredient picker use the same prompt. The catalogue's foods are `ReferenceCatalogue.foods` (HealthCore), loaded through `ReferenceSearch.catalogue()`.
- **Other plans (triage map).** Plan 68 (servings and units) changes `AmountForm`/`AmountFields`, and plan 70 (Faster Add Food) changes Add Food's flow; both may land first. Plan 72 adds the iPhone Undo banner and delete confirmation (B11). Plan 73 changes `FoodForm`. Plan 74's B20 wants a barcode hit on an existing food to open its detail, which this plan provides. Plan 80 adds the Settings gear to every tab (D4) and depends on this toolbar. Plan 81 does the larger-text pass across the app.

## Architectural Approach

```mermaid
flowchart LR
    Tap["Tap a food (iPhone)"] --> Detail["FoodDetail (pushed)"]
    Select["Select a food (iPad, Mac)"] --> Inspector["Inspector: same FoodDetail content"]
    Detail --> Edit["Edit → existing editors (FoodsView sheet)"]
    Detail --> Log["Log… → LogFoodSheet (FoodsView sheet)"]
    Inspector --> Edit
    Inspector --> Log
    Menu["Food > Log… ⌘L / context menu"] --> Log
    Log --> Store["Meal.spokenTarget + FoodEntry.log in edit(undoManager:)"]
    Toolbar["iOS toolbar: Scan Food, + menu, Edit, filter menu"] --> Sheets["existing FoodSheet cases"]
```

### Shared food detail

**Objective**: one read-only view of a food or recipe, used by the iPhone detail and the iPad and Mac inspector.

Grow `FoodInspector` into the shared detail (rename it, for example to `FoodDetail`, if that reads better; keep it in `HealthTracker/Foods/`). It takes `onEdit` and `onLog` actions and keeps never writing the food itself.

- Its top section has Log… (`food-detail-log`) beside the existing Edit… (`inspector-food-edit`, kept so existing tests and the README's wording hold). Log… is always enabled: `AmountForm` already disables Save when no amount it offers scales (see the refinement row in Clarifications).
- New sections, shown only when they have content: **Method** for a recipe (`recipeMethod` as selectable multi-line text, in the order written), **Source** for a recipe's `recipeSourceURL` (a `Link` when it parses as a URL, else plain text), and **Notes** for a food's `notes`.
- Serving weights and volumes in the details show at most one decimal (`fractionLength(0...1)`), display only.
- The compact presentation (`FoodDetailScreen` or similar) wraps the same content for a push: inline navigation title of the food's name, Edit as the trailing navigation-bar button (text, standard placement), and in the toolbar a Favourite toggle (`Favorites.title`, `Favorites.systemImage`, `Favorites.toggle`, undoable) and, for a recipe that can be shared, `ShareRecipeButton`. The pane's own title header stays, so a long name wraps in full.

### Foods list: tap, push and Log…

**Objective**: detail-first on every platform where it applies, with the sheets still presented from `FoodsView`'s single sheet modifier.

- Where the inspector isn't available (iPhone, compact iPad), `openItem` pushes the detail for a food or recipe (`@State` detail food plus `navigationDestination(item:)`), instead of `sheet = .edit`. Scans and reference foods behave as now.
- On iOS with the inspector available, a tap that selects one food also sets `inspectorShown = true`, as `showDetails` does for a reference food. Edit mode's multiple selection is unaffected.
- Mac: double-click and Return keep opening the editor.
- When `usesInspector` turns true while a detail is pushed, the existing `onChange(of: usesInspector)` pops it and selects its food (Clarifications, refinement).
- `FoodSheet` gains `.log(Food)`. The detail's Edit and Log… call back into `FoodsView`, which sets `sheet`, so the one-sheet rule holds while the detail is pushed. `.log` lists its food in `FoodSheet.foods`, so a merge or deletion elsewhere closes it, and the same `onChange(of: foods…)` pops the pushed detail when its food goes.
- The context menu gets Log… for exactly one food (after Edit…).
- A focused scene value (for example `logFood`) is set while Foods has exactly one food selected and `sheet == nil`; `FoodCommands` adds **Log…** (⌘L, see Clarifications) after Log Meal Again Today, disabled otherwise.

### Log… sheet

**Objective**: log a food to today from Foods in one short form, through the existing helpers.

A new view (for example `LogFoodSheet`, in `HealthTracker/Foods/`) in a `NavigationStack`: the food's `AmountForm` with `initial: food.suggestedAmount`, plus a Meal picker (Breakfast, Lunch, Dinner, Snack) defaulting to `MealType.default(forHour:)` for now. If `AmountForm` has no way to add a section, give it an optional leading section (a `@ViewBuilder` parameter defaulting to empty) rather than copying it; keep the change small, since plans 68 and 70 also edit it, and merge `main` before starting. Cancel closes.

Save runs one `modelContext.edit(undoManager:)` with the presenting window's undo manager: `Meal.spokenTarget(meal: chosen, day: nil, in:)` then `FoodEntry.log([SpokenLogItem(food:amount:)], into:in:)`. Nothing is written with `context.insert` in the view. The sheet then closes and the detail stays. If plan 72's Undo banner is on `main` by then, show it after the log ("Logged … to Lunch", per that plan's wording); otherwise show nothing extra (the Logged count in the detail updates).

### iOS toolbar and empty state

**Objective**: two clear trailing controls and a labelled filter, and an empty state that offers the first step.

Inside `#if os(iOS)` (the Mac branch keeps its buttons and its star toggle exactly as they are):

- **Trailing (`.primaryAction`):** Scan Food (`scan-food`, keeps `FoodsTip`), then a `Menu` labelled "Add" with the `plus` symbol (`foods-add-menu`) holding New Food (`add-food`), New Recipe (`add-recipe`), a divider, Import Recipe From a Link or Photos… (`import-recipe-link-or-photos`) and Import Recipe File… (`import-recipe-file`). The menu's item titles are full sentences of what they do; the identifiers are the old buttons', so tests find them once the menu is open. A plain menu, no primary action (a primary action is lost when the toolbar overflows, as the current comment says).
- **Leading (`.topBarLeading`):** `EditButton` (`foods-edit`) and a filter `Menu` ("Filter", `line.3.horizontal.decrease.circle`, `.fill` while favourites are shown, `foods-favorites-filter`) with a picker: All Foods, Favourites. It sets the same `favoritesOnly` scene storage, so `reveal`, `select` and the No Favourites state keep working. The filter menu hides while editing.
- **Empty state:** the No Foods `ContentUnavailableView` gets `actions:` Scan Food (`foods-empty-scan-food`) and New Food (`foods-empty-new-food`), setting the same `sheet` values as the toolbar, on every platform (it costs the Mac nothing and D9 asks for one pattern).

### Search all foods

**Objective**: make it plain that Foods' search reaches every food, not only the list on screen, with the same words and component as Add Food.

- **Shared component.** Plan 70 introduces it for Add Food; if it isn't on `main` when this plan runs, build it here, in `HealthTracker/Foods/` beside `ReferenceFoodsSection`, so plan 70 reuses it. It provides the prompt string ("Search All Foods"), the scope row, a "My Foods" section wrapper and the existing `ReferenceFoodsSection`. Keep it a few small views, not a framework.
- **Count.** A HealthCore function turns the catalogue's count into a round "at least" figure (for example 12,345 → 12,000, shown as "12,000+"), with Linux tests for the rounding. The app reads the count from the loaded catalogue; until it has loaded, the scope row leaves the number out ("Search your foods and Reference Foods from …").
- **Foods tab.** Prompt "Search All Foods" on every platform. On iOS, while `searchPresented` is true and the text is empty, the first list row is the scope row (`foods-search-scope`, not selectable, no context menu). While searching, the user's matches sit in a "My Foods" section (`foods-section-my-foods`), followed by "Reference Foods" as now. The No Results state and the favourites filter keep working (Favourites hides Reference Foods, as now).
- **Text.** The strings follow `docs/ui-text.md`: "My Foods" and "Reference Foods" as in the glossary. Add "Search All Foods" to the glossary's My Foods or Reference Foods entry as the search prompt, if plan 70 hasn't already.

### Small fixes

**Objective**: B18's sheet change and B19's row layout.

- **B18.** `ReferenceFoodDetail`'s Add to My Foods in the `.reference` sheet case calls `addToMyFoods([reference])` and sets `sheet = nil`, instead of opening `.editFood(copy)`. The copy is selected, as the context menu's Add to My Foods does. The name is kept.
- **B19.** `FoodRow`'s subtitle becomes one `Text` built by concatenation or one localized string ("Brand · 110 kcal per ⅔ cup · ★ 4"), with the recipe icon as an inline `Image` inside it, hidden from VoiceOver as now. The rating keeps its "Rated 4 of 5" accessibility label (combine the row's accessibility label explicitly if one concatenated `Text` can't carry it). At accessibility text sizes the subtitle simply wraps as a sentence; no separate trailing column.

### Tests

**Objective**: cover each change with gate tests and capture evidence, without slowing the suite.

- **New gate class `FoodDetailTests`** (add it to the `foods` and `recipes` lists in `.github/scripts/ui-test-selection.sh`): on iPhone, tap a recipe → the detail shows its method, ingredients and nutrients; Edit opens the recipe editor; Back returns. Tap a food → Log… → pick a meal and amount → Save → the Log shows the entry today. On the Mac, ⌘Z then removes it (one undo step). On the Mac and iPad, select a food → the inspector's Log… works; on the Mac, Food > Log… is enabled with one food selected and disabled with two.
- **Toolbar and empty state** checks go in the same class: the "+" menu lists its four items; the filter menu switches to Favourites and back; the empty state's buttons open Scan Food and New Food.
- **Search:** in `FoodDetailTests` (or `ReferenceFoodsTests`, which owns reference search): the search field's placeholder is "Search All Foods"; on iPhone, activating search shows `foods-search-scope`; typing a term that matches one of the seed's foods and a reference food shows the "My Foods" section above "Reference Foods". The HealthCore count rounding has unit tests.
- **B18:** extend `ReferenceFoodsTests` (it owns the reference sheet): Add to My Foods closes the sheet and the copy's row is selected, with no Edit Food.
- **Existing tests:** add helpers to `UITestSupport.swift`, for example `openFoodEditor(_ name:)` (iPhone: tap the row, then Edit in the detail; elsewhere unchanged) and `pressFoodsAddItem(_ identifier:)` (iOS: open `foods-add-menu`, then the item; Mac: the toolbar button), and switch every caller that tapped a row to edit or pressed `add-food`, `add-recipe`, `import-recipe…` or the old star toggle. `testFoodsInspector` gains a Log… check.
- **Evidence (`testEvidence…`):** one test in `FoodDetailTests` with the seed of recipes and photos: the iPhone detail of a recipe with method and photo, of a plain food, the open "+" menu, the filter menu, the empty state, and a recipe row at an accessibility text size (B19, keeping its `-UIPreferredContentSizeCategoryName` launch argument). One launch per seed; switch colour scheme with `setAppearance(_:in:)`.

## Risk Considerations and Mitigation Strategies

<details>
<summary>Technical Risks</summary>

- **Sheets over a pushed view on iOS.** Presenting `FoodsView`'s sheet while a detail is pushed could fail to present, or reset the push when `sheet` changes.
    - **Mitigation**: keep the push state separate from `sheet`; the `FoodDetailTests` gate test opens Edit and Log… from the detail on iPhone. If presenting from the root fails, give the pushed detail its own single sheet modifier on iOS only (the multiple-sheets problem is macOS's) and record why in a comment.
- **Toolbar writes that don't re-render (issue #34).** New toolbar buttons and menu items set `sheet` or `favoritesOnly`.
    - **Mitigation**: keep `.observes(sheet == nil)`, and make sure the filter menu's binding is the stored scene storage, read in the body.
- **List identity.** `.contextMenu(forSelectionType:primaryAction:)` stays one modifier (its comment explains why); only `openItem` changes.
- **A shortcut clash for ⌘L.**
    - **Mitigation**: checked on the Mac VM; fallback ⌃⌘L, as recorded in Clarifications.
</details>

<details>
<summary>Implementation Risks</summary>

- **Merge conflicts with plans 68, 70, 72, 73 and 80.** `AmountForm`, the Foods toolbar and `FoodsView` are shared.
    - **Mitigation**: merge `main` before each task; keep `AmountForm`'s change to an optional section; leave delete, the food form and the gear to their plans.
- **Many UI tests touch the old toolbar and row taps.**
    - **Mitigation**: route them through two helpers; run `ios --changed` and `macos --changed` on the Mac VM, which select by changed files as CI will.
- **Build warnings fail CI.** Write warning-free code; the VM's `build` job checks both platforms.
</details>

## Success Criteria

### Primary Success Criteria

1. On iPhone, tapping any food or recipe in Foods pushes a read-only detail with its nutrition, servings, a recipe's ingredients and method (and source and notes when present), with Edit and Log…; nothing in it writes the food except the Favourite toggle, which is undoable.
2. Log… logs the chosen amount to today's meal of the chosen type (joining the latest such meal, else a new one) in one undoable change, from the iPhone detail, the iPad and Mac inspector, the context menu, and the Mac's Food > Log… (⌘L, or the recorded fallback).
3. On iOS, the Foods toolbar shows Scan Food and a "+" menu at the trailing edge, Edit and a labelled filter menu at the leading edge; nothing overflows into More at default text size on iPhone. The Mac toolbar is unchanged.
4. The No Foods state has working Scan Food and New Food buttons.
5. Add to My Foods from a reference food's sheet closes it and selects the copy, without opening Edit Food; the copy keeps its name.
6. A recipe row's subtitle wraps as one sentence at default and accessibility sizes.
7. Foods' search prompt reads "Search All Foods" on iOS and macOS; on iOS an empty active search shows the scope row with the catalogue's rounded count; results show "My Foods" then "Reference Foods", using the same component as Add Food.
8. CI passes (no warnings), and the PR carries iOS and macOS screenshots of every changed screen and a video of tap → detail → Log… → entry in Today on iPhone, meeting POST_EXECUTION's Demo Readiness checklist (empty state, recipe with photo and method, plain food without photo, favourites filter on).

## Self Validation

1. `cd Packages/HealthCore && swift test` passes on Linux (no HealthCore change is expected; it guards against accidental ones).
2. `.github/scripts/ui-test-selection.sh --check` reports no unmapped path, and `FoodDetailTests` appears in the `foods` and `recipes` lists.
3. `grep -n "context.insert\|modelContext.insert" HealthTracker/Foods/LogFoodSheet.swift` (or the chosen file) finds nothing: logging goes through `FoodEntry.log`.
4. On a Mac VM: `scripts/mac-vm/run.sh packages`, `build`, `ios --changed` and `macos --changed`, then `ios --evidence` limited to `FoodDetailTests` if the runner supports a filter. On exit status 75, mark the PR ready and let CI run.
5. Open the evidence screenshots from the VM or CI artifacts and check the scope row and the "My Foods" and "Reference Foods" headers in a search screenshot, and: the iPhone recipe detail shows Method text and the Edit and Log… controls; the "+" menu shows four items with no frying-pan or tray icon in the bar; the filter symbol is filled with Favourites on; the empty state shows two buttons; the larger-text recipe row's subtitle wraps as a sentence.
6. Record a screen video of the iPhone flow (tap recipe → detail → Log… → Save → Today shows it) from the UI test or the simulator and attach it to the PR.
7. Add the `ui-evidence` label once the code is final, re-run CI for iPad screenshots, then remove the label.

## Documentation

- **README.md**: line 11 (the Foods inspector: add Log…, method, source and notes; on iPhone a tap opens the same details); the Recipes "Build" bullet ("always open in the recipe editor" becomes "open their details; Edit opens the recipe editor"); the Food menu sentence gains Log… (⌘L); mentions of the "Foods toolbar's New Recipe" and "Import Recipe > From a Link or Photos… in the Foods toolbar" become the "+" menu on iOS (the Mac toolbar wording stays).
- **docs/ui-text.md**: "Log…" follows the existing "Log (verb)" entry. Add "Search All Foods" as the search prompt to the glossary (unless plan 70 already did).
- **README.md** (search): where it describes searching Foods for Reference Foods, say the search covers My Foods and Reference Foods, shown in two sections.
- **CLAUDE.md**: no change. The plan follows existing rules (one sheet per screen, menu command with shortcut, writes through HealthStore helpers).

## Resource Requirements

### Development Skills

SwiftUI navigation and toolbars on iOS and macOS, SwiftData through the project's HealthStore helpers, XCUITest on iPhone, iPad and Mac.

### Technical Infrastructure

The Mac VMs (`scripts/mac-vm/run.sh`) and GitHub Actions CI. No new dependency.

## Integration Strategy

Implement after plans 70 and 72 if they're merged by then (order in the triage: 70, 83, 72, 71, 75); merge `main` first and use their `AmountForm` and Undo banner as they stand. Plan 74 (B20) and plan 80 (D4 gear) build on this plan's detail and toolbar.

## Notes

- Finding check: all six findings hold at a40ac8c. Two parts are narrowed, not dropped: B18's "round serving weights in the form" is done in the detail only, because the form edits the stored CNF value; B4's "Mac toolbar can stay" and D8's "keep the Mac toolbar" are followed.
- The search change came from user feedback during planning, not from the review's findings; plan 70 applies the same rule to Add Food.
- Out of scope: the recipe ingredient picker's search (plan 76), delete confirmation and the merge button (B11, plan 72), the food form (plan 73), scan and barcode behaviour (plan 74), recipe editor order (plan 76), the Weight and Log empty states (plans 77 and 71), the Settings gear (plan 80), a broader larger-text pass (plan 81).
- 2026-12-16 (refinement): Log… no longer has its own disabled state (`AmountForm` covers it); a pushed detail pops when the inspector becomes available; Log…'s undo is tested on the Mac only; reference foods keep Add to My Foods without Log…; recorded the entry time rule from `SpokenLogTarget`. Folded in the user's search feedback (Search All Foods, scope row, My Foods and Reference Foods sections, shared with plan 70).

### Change Log

- 2026-12-25: Checked against `origin/main` (06cfc6d) and adapted. Plans 70, 72, 73, 74, 80, 83 and 87 have shipped since the plan was written.
  - **Reused, not built:** `FoodSearchScope`, `MyFoodsSection`, the scope footer and the rounded catalogue count (plan 70), the "Search All Foods" prompt and glossary entry (plan 87), and `AmountForm`'s `leading` section and confirm title. So HealthCore doesn't change, and the My Foods header keeps its identifier `my-foods-header`.
  - **Undo banner:** plan 72's is on `main`, so Log… offers "Logged Olive oil to Dinner" with Undo on iOS, on the pushed details if they're showing, else on the list.
  - **One Edit on iPhone:** in the navigation bar. The Edit… row is only in the inspector.
  - **Show Food and a barcode that finds your own food** open the food's details (inspector or pushed) over the list scrolled to its row. A saved scan, a merge, Add to My Foods and similar select the row and scroll to it.
  - **iPad:** any food newly selected shows its details, by a tap or by the app (a merge's result, for example). Hiding the inspector deselects the food, so tapping it again opens its details.
  - **Menu commands** (Log…, Favourites, Quick Look Photo, Merge) act on the pushed details' food, not on a selection left in the list behind them.
  - **Log… closes when its food is deleted** elsewhere, unlike an editor (issue #426): there's nothing left to log, and no typed text to keep.
  - **"+" menu:** new kinds of import go at its end, which leaves plan 90's restaurant menu a place.
  - **No `openFoodEditor` test helper:** the existing helpers use the context menu's Edit…, which didn't change. `FoodDetailTests` covers a tap followed by Edit.

### Dependency Diagram

```mermaid
graph TD
    001[Task 01: Shared food detail] --> 003[Task 03: Foods detail wiring and Log…]
    002[Task 02: Log… sheet] --> 003
    004[Task 04: iOS toolbar, empty state, B18, B19] --> 003
    003 --> 005[Task 05: Search all foods]
    003 --> 006[Task 06: Update existing UI tests]
    004 --> 006
    003 --> 007[Task 07: FoodDetailTests]
    004 --> 007
    005 --> 007
    006 --> 007
    003 --> 008[Task 08: README]
    004 --> 008
    005 --> 008
```

Tasks 03, 04 and 05 all edit `FoodsView.swift`, so they run one after another.

## Execution Blueprint

**Validation Gates:**
- Reference: `/config/hooks/POST_PHASE.md`

### ✅ Phase 1: Building blocks
**Parallel Tasks:**
- ✔️ Task 01: Shared read-only food detail — completed
- ✔️ Task 02: Log… sheet — completed
- ✔️ Task 04: iOS Foods toolbar, empty state, Add to My Foods and recipe rows — completed

### ✅ Phase 2: Detail-first Foods
**Parallel Tasks:**
- ✔️ Task 03: Foods: tap opens the detail, Log… everywhere (depends on: 01, 02, 04) — completed

### ✅ Phase 3: Search and existing tests
**Parallel Tasks:**
- ✔️ Task 05: Search all foods on the Foods tab (depends on: 03) — completed
- ✔️ Task 06: Update existing UI tests (depends on: 03, 04) — completed

### ✅ Phase 4: New tests and docs
**Parallel Tasks:**
- ✔️ Task 07: FoodDetailTests: gate and evidence tests (depends on: 03, 04, 05, 06) — completed
- ✔️ Task 08: README updates (depends on: 03, 04, 05) — completed

### Post-phase Actions

Open the PR with the screenshots and video from task 07, per POST_EXECUTION's "Pull Request UI Evidence"; add `ui-evidence` once the code is final, re-run, then remove it.

### Execution Summary
- Total Phases: 4
- Total Tasks: 8

## Execution Summary

**Status**: ✅ Completed Successfully, after fixes from an independent review
**Completed Date**: 2026-12-25

### Results

Tapping a food or recipe in Foods opens its details first: pushed on iPhone, in the inspector on iPad and the Mac. They have Log…, Edit, a recipe's method and source, and a food's notes. Log… is also in the context menu and the Mac's Food menu (⌘L). On iPhone and iPad the toolbar is Scan Food and one "+" menu, with the favourites filter in a menu beside Edit. No Foods has Scan Food and New Food buttons, and a search says it covers all foods. The Change Log lists where this differs from the plan.

Checked on the Mac VMs:

- After the review's fixes: `packages` (four packages), `macos --changed` (140 tests), and on iPhone the classes the time cap can defer (`BarcodeTests`, `ScanFlowTests`, `DuplicateFoodTests`, `RecipeTests`, `AddFoodTests`, `ScrollingTests`, `ReferenceFoodsTests`, `FoodFormTests`) all passed. On iPad the changed classes in the iPad job's list passed. `BarcodeTests`, which isn't in it, had two failures there, in checks this plan doesn't touch.
- Before them: `ios --changed` ran every gate test, with 132 passes and two failures. One was a missed test caller, since fixed. The other, `UndoTests.testDiscardChangesInTheFoodFormAndRecipeEditor`, is known on the iPhone VM: a tap lands on the keyboard.
- On the final code, with `main` (#439, #440) merged: `build` (no warnings), and `FoodDetailTests`, `LoggingFlowTests`, `QuickLoggingTests`, `UndoTests` and `SmokeTests` on both platforms, with only that known failure.

HealthCore's 674 tests pass on Linux.

### Code Review

Failed: the gate was skipped, with no certified review. An independent, uncertified review was done instead (below).

### Noteworthy Events

- The review gate ran once, with `ANTHROPIC_MODEL=opus`. Its result, shortened to leave out account details: `kind` "skipped", `reason` "no-reviewer-candidate", `action` "continue". There were no findings to act on.
- **The independent review** (one Opus agent, given the plan and the diff; it read the code and ran nothing on a Mac) found no high-severity defects. All nine findings were acted on:
  1. *Mac: rows could be cut off when a search matches every food*, because the foods move into a section without their list changing. The row-measuring workaround (issue #388) now also runs when a search starts or ends. This one was reasoned from the code, not reproduced.
  2. *Favourites and Quick Look Photo ignored the pushed details.* They now act on that food.
  3. *iPad: tapping the selected food again after hiding the inspector did nothing.* Fixed, and tested in `FoodsWeightInspectorTests`. Its second half, that a selection the app makes also opens the inspector, is kept on purpose (Change Log).
  4. *No Foods could cover the search scope row.* It's hidden while that row shows.
  5. *Dismissing a scan over pushed details put the Undo banner on the list behind.* It's now on the details.
  6. *The Show Food scroll check couldn't fail*, with five foods on screen. `ScrollingTests` now does it with a food far down the list.
  7. *The chosen meal wasn't checked.* `FoodDetailTests` now finds the food in Dinner.
  8. *Selecting the added copy wasn't checked.* `ReferenceFoodsTests` now does.
  9. *README's Share bullet* didn't mention the details' button.
- **A test that passed by luck.** `LoggingFlowTests` opened Scan Food from No Foods with the real camera, and iOS's camera alert raced its tap on Cancel. It passed three times before failing once. It now uses the stub camera, as the scan tests do.
- #440 (issue #436) landed during the work, so Food > Log… also follows its rule: off while the window shows a form.
- `BarcodeTests.testUSBarcodeComesFromFoodDataCentral` tapped a row to reach the editor, a caller the first pass missed. The full iPhone run found it.

### Necessary follow-ups

- `BarcodeTests` can't run whole on iPad (its tab badge and Product Found nutrition checks). Fix them if it should join the iPad job.
- `FoodDetailTests`' duration and budget lines come from single Mac VM runs. Replace them after a full run on `main`.
- Not verifiable here: the feel on a real iPhone or iPad, VoiceOver's reading order, and ⌘L beside third-party apps' shortcuts.
