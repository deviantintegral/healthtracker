# UI text inventory

Generated from commit `bc04daf564d0e12223b6a570552ba390b325fd1f` by `python3 scripts/ui-strings.py --output <this file>`.
It is a grep over known call shapes, so it over-collects: drop rows that are not copy.

Columns: **Location** is `path:line`. **Kind** is guessed from the call shape (title, button, menu, header, description, empty state, alert, help, VoiceOver, Siri, permission, other). **Current text** lists every literal on that source line, joined with ` / `; Swift interpolation `\(…)` is kept verbatim. **Verdict** is `keep`, `change` or `drop` (not copy: an identifier, symbol name, format string or stub data). **New text** and **Rule** (a rule from `docs/ui-text.md`) are filled in for every `change`.

Out of scope: reference food names, `Credits.rtf`, UI-test seed and stub data, model prompts, log messages, identifiers and stored values.

## Log

| Location | Kind | Current text | Verdict | New text | Rule |
| --- | --- | --- | --- | --- | --- |
| HealthTracker/Log/DayNavigation.swift:19 | button | "Previous Day" | | | |
| HealthTracker/Log/DayNavigation.swift:22 | label | "Day" | | | |
| HealthTracker/Log/DayNavigation.swift:25 | button | "Today" | | | |
| HealthTracker/Log/DayNavigation.swift:28 | button | "Next Day" | | | |
| HealthTracker/Log/DayNavigation.swift:60 | description | "Previous Week" / "Previous Day" | | | |
| HealthTracker/Log/DayNavigation.swift:71 | description | "Next Week" / "Next Day" | | | |
| HealthTracker/Log/DayNavigation.swift:75 | button | "Go to Today" | | | |
| HealthTracker/Log/EntryForm.swift:59 | other | "entry-food-\(food.name)" | | | |
| HealthTracker/Log/EntryForm.swift:69 | header | "Favourites" | | | |
| HealthTracker/Log/EntryForm.swift:71 | other | "entry-favorite-\(food.name)" | | | |
| HealthTracker/Log/EntryForm.swift:77 | header | "Recent" | | | |
| HealthTracker/Log/EntryForm.swift:79 | other | "entry-recent-\(recent.food.name)" | | | |
| HealthTracker/Log/EntryForm.swift:83 | header | "All Foods" | | | |
| HealthTracker/Log/EntryForm.swift:85 | other | "entry-food-\(food.name)" | | | |
| HealthTracker/Log/EntryForm.swift:95 | label | "No Foods" | | | |
| HealthTracker/Log/EntryForm.swift:97 | description | "Add foods in the Foods section, or search for common foods such as apples or flour." | | | |
| HealthTracker/Log/EntryForm.swift:105 | label | "No Results for “\(searchText.trimmed)”" | | | |
| HealthTracker/Log/EntryForm.swift:107 | description | "Check the spelling or try a new search, or scan the food's label." | | | |
| HealthTracker/Log/EntryForm.swift:119 | other | "Search Foods" | | | |
| HealthTracker/Log/EntryForm.swift:120 | title | "Add Food" | | | |
| HealthTracker/Log/EntryForm.swift:150 | button | "Cancel" | | | |
| HealthTracker/Log/EntryForm.swift:193 | button | "Scan Label" | | | |
| HealthTracker/Log/EntryForm.swift:246 | description | "Recipe" | | | |
| HealthTracker/Log/EntryForm.swift:328 | description | "grams (g)" | | | |
| HealthTracker/Log/EntryForm.swift:329 | description | "millilitres (ml)" | | | |
| HealthTracker/Log/EntryForm.swift:389 | label | "Unit" | | | |
| HealthTracker/Log/EntryForm.swift:398 | description | "Amount" | | | |
| HealthTracker/Log/EntryForm.swift:402 | label | "Enter an amount greater than zero." | | | |
| HealthTracker/Log/EntryForm.swift:407 | label | "Energy" | | | |
| HealthTracker/Log/EntryForm.swift:415 | other | "Amount" | | | |
| HealthTracker/Log/EntryForm.swift:418 | other | "Amount" | | | |
| HealthTracker/Log/EntryForm.swift:449 | button | "Save" | | | |
| HealthTracker/Log/EntryForm.swift:500 | button | "Cancel" | | | |
| HealthTracker/Log/EntryForm.swift:512 | button | "Scan Barcode" | | | |
| HealthTracker/Log/EntryForm.swift:517 | button | "Scan Label" | | | |
| HealthTracker/Log/LogInspector.swift:51 | label | "Meal" | | | |
| HealthTracker/Log/LogInspector.swift:52 | label | "Time" | | | |
| HealthTracker/Log/LogInspector.swift:55 | header | "Amount" | | | |
| HealthTracker/Log/LogInspector.swift:65 | header | "Nutrients" | | | |
| HealthTracker/Log/LogInspector.swift:68 | description | "No nutrients recorded." | | | |
| HealthTracker/Log/LogInspector.swift:103 | description | "Change Amount" | | | |
| HealthTracker/Log/LogInspector.swift:220 | description | "Nothing logged" | | | |
| HealthTracker/Log/LogInspector.swift:224 | description | "1 food · \(energy)" | | | |
| HealthTracker/Log/LogInspector.swift:225 | description | "\(count) foods · \(energy)" | | | |
| HealthTracker/Log/LogInspector.swift:253 | description | "Edit Meal" | | | |
| HealthTracker/Log/LogView.swift:85 | button | "Paste Meal" | | | |
| HealthTracker/Log/LogView.swift:87 | help | "Paste the copied meal onto this day" | | | |
| HealthTracker/Log/LogView.swift:91 | button | "New Meal" | | | |
| HealthTracker/Log/LogView.swift:207 | description | "Log Again" | | | |
| HealthTracker/Log/LogView.swift:215 | description | "Log Again" | | | |
| HealthTracker/Log/LogView.swift:233 | description | "Paste Meal" | | | |
| HealthTracker/Log/LogView.swift:291 | other | "Select a food to change its amount, or a meal to change its time, type or note." | | | |
| HealthTracker/Log/LogView.swift:608 | button | "Edit Amount…" | | | |
| HealthTracker/Log/LogView.swift:610 | button | "Log Again Today" | | | |
| HealthTracker/Log/LogView.swift:613 | button | "Delete" | | | |
| HealthTracker/Log/LogView.swift:615 | button | "Edit Meal…" | | | |
| HealthTracker/Log/LogView.swift:660 | alert | "Delete this meal and its foods?" | | | |
| HealthTracker/Log/LogView.swift:661 | button | "Delete Meal" | | | |
| HealthTracker/Log/LogView.swift:678 | button | "Add Food" | | | |
| HealthTracker/Log/LogView.swift:688 | menu | "Meal Actions" | | | |
| HealthTracker/Log/LogView.swift:689 | button | "Edit Meal…" | | | |
| HealthTracker/Log/LogView.swift:691 | button | "Log Meal Again Today" | | | |
| HealthTracker/Log/LogView.swift:694 | button | "Copy Meal" | | | |
| HealthTracker/Log/LogView.swift:697 | button | "Delete Meal…" | | | |
| HealthTracker/Log/LogView.swift:724 | button | "Edit Amount…" | | | |
| HealthTracker/Log/LogView.swift:725 | button | "Log Again Today" | | | |
| HealthTracker/Log/LogView.swift:727 | button | "Delete" | | | |
| HealthTracker/Log/LogView.swift:761 | button | "Add Food" | | | |
| HealthTracker/Log/LogView.swift:779 | menu | "Meal Actions" | | | |
| HealthTracker/Log/LogView.swift:780 | button | "Edit Meal…" | | | |
| HealthTracker/Log/LogView.swift:791 | VoiceOver | "\(meal.mealType.name), nothing logged, \(time)" | | | |
| HealthTracker/Log/LogView.swift:836 | description | "Added to today's \(names.formatted(.list(type: .and)))" | | | |
| HealthTracker/Log/LogView.swift:851 | button | "Show Today" | | | |
| HealthTracker/Log/LogView.swift:854 | button | "Dismiss" | | | |
| HealthTracker/Log/LogView.swift:858 | help | "Dismiss" | | | |
| HealthTracker/Log/MealForm.swift:81 | button | "Cancel" | | | |
| HealthTracker/Log/MealForm.swift:84 | button | "Save" | | | |
| HealthTracker/Log/MealForm.swift:96 | other | "New Meal" | | | |
| HealthTracker/Log/MealForm.swift:97 | other | "Edit Meal" | | | |
| HealthTracker/Log/MealForm.swift:155 | label | "Meal" | | | |
| HealthTracker/Log/MealForm.swift:159 | label | "Note" | | | |
| HealthTracker/Log/MealForm.swift:169 | label | "Time" | | | |
| HealthTracker/Log/MealForm.swift:171 | label | "Time" | | | |
| HealthTracker/Log/QuickLogCommands.swift:60 | other | "Copy Meal" | | | |
| HealthTracker/Log/QuickLogCommands.swift:61 | other | "Paste Meal" | | | |
| HealthTracker/Log/QuickLogCommands.swift:84 | menu | "Food" | | | |
| HealthTracker/Log/QuickLogCommands.swift:85 | button | "Log Again Today" | | | |
| HealthTracker/Log/QuickLogCommands.swift:88 | button | "Log Meal Again Today" | | | |
| HealthTracker/Log/QuickLogCommands.swift:92 | button | "Add to Favourites" | | | |
| HealthTracker/Log/QuickLogCommands.swift:97 | button | "Add to My Foods" | | | |
| HealthTracker/Log/QuickLogCommands.swift:102 | button | "Review Scan…" | | | |
| HealthTracker/Log/QuickLogCommands.swift:105 | button | "Rescan" | | | |

## Add Food

| Location | Kind | Current text | Verdict | New text | Rule |
| --- | --- | --- | --- | --- | --- |

## Today

| Location | Kind | Current text | Verdict | New text | Rule |
| --- | --- | --- | --- | --- | --- |
| HealthTracker/Today/DaySummarySections.swift:23 | header | "Calories" | | | |
| HealthTracker/Today/DaySummarySections.swift:24 | label | "Goal" / "No goal set" | | | |
| HealthTracker/Today/DaySummarySections.swift:28 | label | "Food" | | | |
| HealthTracker/Today/DaySummarySections.swift:52 | description | "Nutrients" | | | |
| HealthTracker/Today/TodayInspector.swift:31 | other | "Select a row to see where its number came from." | | | |
| HealthTracker/Today/TodayInspector.swift:33 | description | "Food" | | | |
| HealthTracker/Today/TodayInspector.swift:40 | other | "Select a row to see where its number came from." | | | |
| HealthTracker/Today/TodayInspector.swift:96 | description | "Not listed by" | | | |
| HealthTracker/Today/TodayInspector.swift:99 | description | "These foods don't list \(nutrient.name), so the total is at least this much." | | | |
| HealthTracker/Today/TodayInspector.swift:101 | description | "None of these foods list \(nutrient.name)." | | | |
| HealthTracker/Today/TodayInspector.swift:112 | description | "Not listed" | | | |
| HealthTracker/Today/TodayInspector.swift:117 | description | "Nothing logged today." | | | |
| HealthTracker/Today/TodayInspector.swift:118 | description | "No \(mealType.name) logged today." | | | |
| HealthTracker/Today/TodayInspector.swift:124 | description | "Active Energy" | | | |
| HealthTracker/Today/TodayInspector.swift:127 | label | "Source" / "Apple Health" | | | |
| HealthTracker/Today/TodayInspector.swift:130 | label | "Updated" | | | |
| HealthTracker/Today/TodayInspector.swift:134 | description | "Recorded by Apple Health on iPhone." | | | |
| HealthTracker/Today/TodayInspector.swift:139 | description | "No activity data" | | | |
| HealthTracker/Today/TodayInspector.swift:153 | description | "Goal" | | | |
| HealthTracker/Today/TodayInspector.swift:154 | description | "No goal set" | | | |
| HealthTracker/Today/TodayInspector.swift:159 | other | "In effect since" | | | |
| HealthTracker/Today/TodayInspector.swift:175 | description | "Calories Remaining" | | | |
| HealthTracker/Today/TodayInspector.swift:177 | description | "Set a goal to see calories remaining." | | | |
| HealthTracker/Today/TodayInspector.swift:183 | description | "Calories Remaining" / "= Remaining" | | | |
| HealthTracker/Today/TodayInspector.swift:185 | description | "Calories Over" / "= Over" | | | |
| HealthTracker/Today/TodayInspector.swift:192 | label | "Goal" | | | |
| HealthTracker/Today/TodayInspector.swift:194 | label | "− Food" | | | |
| HealthTracker/Today/TodayInspector.swift:195 | label | "+ Active Energy" / "None" | | | |
| HealthTracker/Today/TodayInspector.swift:213 | description | "Set a Goal" / "Change Goal" | | | |
| HealthTracker/Today/TodayView.swift:114 | header | "Meals" | | | |
| HealthTracker/Today/TodayView.swift:126 | other | "Nothing logged today." | | | |
| HealthTracker/Today/TodayView.swift:127 | other | "≥ means some of today's foods don't list that nutrient, so the total is at least this much." | | | |
| HealthTracker/Today/TodayView.swift:164 | other | "Show Details" | | | |
| HealthTracker/Today/TodayView.swift:177 | description | "Calories Remaining" | | | |
| HealthTracker/Today/TodayView.swift:181 | description | "Calories Remaining" | | | |
| HealthTracker/Today/TodayView.swift:185 | description | "Calories Over" | | | |
| HealthTracker/Today/TodayView.swift:195 | description | "Active Energy" | | | |
| HealthTracker/Today/TodayView.swift:201 | description | "No activity data" | | | |
| HealthTracker/Today/TodayView.swift:215 | label | "Set a Goal" | | | |
| HealthTracker/Today/TodayView.swift:220 | button | "Set a Goal" | | | |
| HealthTracker/Today/TodayView.swift:310 | label | "Add Food" | | | |
| HealthTracker/Today/TodayView.swift:314 | help | "Add Food to \(row.mealType.name)" | | | |
| HealthTracker/Today/TodayView.swift:315 | VoiceOver | "Add Food to \(row.mealType.name)" | | | |
| HealthTracker/Today/TodayView.swift:324 | description | "Nothing logged" | | | |
| HealthTracker/Today/TodayView.swift:325 | description | "Energy not listed" | | | |
| HealthTracker/Today/TodayView.swift:340 | button | "Connect Apple Health" | | | |

## Foods

| Location | Kind | Current text | Verdict | New text | Rule |
| --- | --- | --- | --- | --- | --- |
| HealthTracker/Foods/Favorites.swift:16 | description | "Add to Favourites" / "Remove from Favourites" | | | |
| HealthTracker/Foods/Favorites.swift:33 | description | "Favourite" | | | |
| HealthTracker/Foods/FoodDraft.swift:17 | description | "Per Serving" | | | |
| HealthTracker/Foods/FoodDraft.swift:18 | description | "Per 100 g" | | | |
| HealthTracker/Foods/FoodDraft.swift:19 | description | "Per 100 ml" | | | |
| HealthTracker/Foods/FoodDraft.swift:28 | description | "1 serving" | | | |
| HealthTracker/Foods/FoodForm.swift:63 | label | "Name" | | | |
| HealthTracker/Foods/FoodForm.swift:66 | label | "Brand" | | | |
| HealthTracker/Foods/FoodForm.swift:68 | label | "Notes" | | | |
| HealthTracker/Foods/FoodForm.swift:69 | label | "Favourite" | | | |
| HealthTracker/Foods/FoodForm.swift:82 | label | "Values Are" | | | |
| HealthTracker/Foods/FoodForm.swift:87 | label | "Serving Name" | | | |
| HealthTracker/Foods/FoodForm.swift:88 | other | "Serving Weight" | | | |
| HealthTracker/Foods/FoodForm.swift:89 | other | "Serving Volume" | | | |
| HealthTracker/Foods/FoodForm.swift:93 | description | "Label" | | | |
| HealthTracker/Foods/FoodForm.swift:95 | description | "Enter values exactly as the label states them. Add the serving weight to log this food in grams." | | | |
| HealthTracker/Foods/FoodForm.swift:100 | header | "Nutrition \(basisDescription)" | | | |
| HealthTracker/Foods/FoodForm.swift:112 | button | "Cancel" | | | |
| HealthTracker/Foods/FoodForm.swift:116 | button | "Hide Photos" / "Show Photos" | | | |
| HealthTracker/Foods/FoodForm.swift:123 | button | "Save" | | | |
| HealthTracker/Foods/FoodForm.swift:165 | description | "per \(draft.servingName.trimmed)" | | | |
| HealthTracker/Foods/FoodForm.swift:166 | description | "per 100 g" | | | |
| HealthTracker/Foods/FoodForm.swift:167 | description | "per 100 ml" | | | |
| HealthTracker/Foods/FoodForm.swift:176 | label | "Name" | | | |
| HealthTracker/Foods/FoodForm.swift:177 | other | "Weight" | | | |
| HealthTracker/Foods/FoodForm.swift:178 | other | "Volume" | | | |
| HealthTracker/Foods/FoodForm.swift:182 | button | "Add Serving Size" | | | |
| HealthTracker/Foods/FoodForm.swift:186 | description | "Other Serving Sizes" | | | |
| HealthTracker/Foods/FoodForm.swift:188 | description | "For example \"1 cup\" weighing 80 g. Per-100 ml foods need the volume." | | | |
| HealthTracker/Foods/FoodForm.swift:276 | VoiceOver | "Check this value: \(flags.map(\.message).joined(separator: " "))" | | | |
| HealthTracker/Foods/FoodForm.swift:298 | button | "Open Settings" | | | |
| HealthTracker/Foods/FoodForm.swift:312 | other | "Nutrition Panel" | | | |
| HealthTracker/Foods/FoodForm.swift:313 | other | "Front" | | | |
| HealthTracker/Foods/FoodForm.swift:335 | other | "New Food" | | | |
| HealthTracker/Foods/FoodInspector.swift:20 | button | "Edit…" | | | |
| HealthTracker/Foods/FoodInspector.swift:25 | other | "Recipe photo" / "Product photo" | | | |
| HealthTracker/Foods/FoodInspector.swift:30 | label | "Logged" | | | |
| HealthTracker/Foods/FoodInspector.swift:45 | label | "Favourite" / "Yes" / "No" | | | |
| HealthTracker/Foods/FoodInspector.swift:47 | label | "Servings" | | | |
| HealthTracker/Foods/FoodInspector.swift:49 | label | "Cooked weight" | | | |
| HealthTracker/Foods/FoodInspector.swift:52 | label | "Rating" | | | |
| HealthTracker/Foods/FoodInspector.swift:54 | VoiceOver | "Rated \(rating) of 5" | | | |
| HealthTracker/Foods/FoodInspector.swift:58 | label | "Label" | | | |
| HealthTracker/Foods/FoodInspector.swift:66 | header | "Ingredients" | | | |
| HealthTracker/Foods/FoodInspector.swift:69 | description | "No ingredients." | | | |
| HealthTracker/Foods/FoodInspector.swift:77 | description | "Deleted" | | | |
| HealthTracker/Foods/FoodInspector.swift:97 | description | "No nutrients recorded." | | | |
| HealthTracker/Foods/FoodInspector.swift:115 | description | "Per \(serving.name)" | | | |
| HealthTracker/Foods/FoodInspector.swift:116 | description | "Per 100 g" | | | |
| HealthTracker/Foods/FoodInspector.swift:117 | description | "Per 100 ml" | | | |
| HealthTracker/Foods/FoodInspector.swift:123 | description | "Nutrients per serving" | | | |
| HealthTracker/Foods/FoodInspector.swift:126 | description | "Nutrients per \(serving.name)" | | | |
| HealthTracker/Foods/FoodInspector.swift:127 | description | "Nutrients per 100 g" | | | |
| HealthTracker/Foods/FoodInspector.swift:128 | description | "Nutrients per 100 ml" | | | |
| HealthTracker/Foods/FoodsView.swift:99 | button | "Add to Favourites" | | | |
| HealthTracker/Foods/FoodsView.swift:132 | other | "Search Foods" | | | |
| HealthTracker/Foods/FoodsView.swift:136 | label | "No Foods" | | | |
| HealthTracker/Foods/FoodsView.swift:138 | description | "Add a food from its nutrition label, then build recipes from your foods. Searching also finds common foods, such as apples or flour." | | | |
| HealthTracker/Foods/FoodsView.swift:148 | label | "No Favourites" | | | |
| HealthTracker/Foods/FoodsView.swift:150 | description | "Star a food to keep it here and at the top of Add Food." | | | |
| HealthTracker/Foods/FoodsView.swift:159 | label | "Favourites" | | | |
| HealthTracker/Foods/FoodsView.swift:162 | help | "Show All Foods" / "Show Only Favourites" | | | |
| HealthTracker/Foods/FoodsView.swift:166 | button | "New Food" | | | |
| HealthTracker/Foods/FoodsView.swift:170 | button | "Scan Barcode" | | | |
| HealthTracker/Foods/FoodsView.swift:174 | button | "Scan Label" | | | |
| HealthTracker/Foods/FoodsView.swift:178 | button | "New Recipe" | | | |
| HealthTracker/Foods/FoodsView.swift:179 | help | "New Recipe" | | | |
| HealthTracker/Foods/FoodsView.swift:183 | button | "Import Recipe" | | | |
| HealthTracker/Foods/FoodsView.swift:184 | help | "Import Recipe from a Link or Photos" | | | |
| HealthTracker/Foods/FoodsView.swift:194 | button | "Merge Foods…" | | | |
| HealthTracker/Foods/FoodsView.swift:217 | description | "Edit Food" | | | |
| HealthTracker/Foods/FoodsView.swift:350 | button | "Review…" | | | |
| HealthTracker/Foods/FoodsView.swift:352 | button | "Rescan" | | | |
| HealthTracker/Foods/FoodsView.swift:356 | button | "Dismiss" | | | |
| HealthTracker/Foods/FoodsView.swift:361 | button | "Edit…" | | | |
| HealthTracker/Foods/FoodsView.swift:364 | button | "Show Details…" | | | |
| HealthTracker/Foods/FoodsView.swift:366 | button | "Add to My Foods" | | | |
| HealthTracker/Foods/FoodsView.swift:373 | button | "Add to Favourites" | | | |
| HealthTracker/Foods/FoodsView.swift:378 | button | "Merge Foods…" | | | |
| HealthTracker/Foods/FoodsView.swift:382 | button | "Delete" | | | |
| HealthTracker/Foods/FoodsView.swift:445 | other | "Select a food to see its details." | | | |
| HealthTracker/Foods/FoodsView.swift:569 | description | "New Food" | | | |
| HealthTracker/Foods/FoodsView.swift:584 | other | "Recipe photo" / "Product photo" | | | |
| HealthTracker/Foods/FoodsView.swift:591 | VoiceOver | "Favourite" | | | |
| HealthTracker/Foods/FoodsView.swift:613 | VoiceOver | "Rated \(rating) of 5" | | | |
| HealthTracker/Foods/FoodsView.swift:630 | description | "Energy unknown" | | | |
| HealthTracker/Foods/FoodsView.swift:632 | description | "1 serving" / "\(servings.formatted()) servings" | | | |
| HealthTracker/Foods/FoodsView.swift:633 | description | "Recipe · \(count) · \(energy) per serving" | | | |
| HealthTracker/Foods/FoodsView.swift:636 | description | "\(energy) per \(serving.name)" | | | |
| HealthTracker/Foods/FoodsView.swift:637 | description | "\(energy) per 100 g" | | | |
| HealthTracker/Foods/FoodsView.swift:638 | description | "\(energy) per 100 ml" | | | |
| HealthTracker/Foods/FoodsView.swift:645 | description | "Never logged" | | | |
| HealthTracker/Foods/FoodsView.swift:646 | description | "Logged once" | | | |
| HealthTracker/Foods/FoodsView.swift:647 | description | "Logged \(count) times" | | | |
| HealthTracker/Foods/FoodsView.swift:658 | other | "Product photo" | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:58 | description | "Food to Keep" | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:60 | description | "The other foods are merged into the one you keep." | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:64 | header | "What Happens" | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:67 | description | "\(plan.kept.name) is a recipe that contains one of these foods, so merging would make it contain itself. Keep another food, or remove that ingredient first." | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:80 | title | "Merge Foods" | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:83 | button | "Cancel" | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:86 | button | "Merge" | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:112 | description | "No log entries need to move." | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:114 | description | "1 log entry will point to \(name). Its logged nutrition doesn't change." | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:116 | description | "\(count) log entries will point to \(name). Their logged nutrition doesn't change." | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:122 | description | "1 recipe ingredient will use \(name), and its recipe is recalculated." | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:124 | description | "\(count) recipe ingredients will use \(name), and their recipes are recalculated." | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:128 | description | "1 food will be removed." | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:129 | description | "\(removed) foods will be removed." | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:132 | description | "\(name) gets the photo from \(donor.name)." | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:133 | description | "\(name) gets the brand \(donor.brand ?? "") from \(donor.name)." | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:134 | description | "\(name) gets the notes from \(donor.name)." | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:135 | description | "\(name) gets the method from \(donor.name)." | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:136 | description | "\(name) gets the source link from \(donor.name)." | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:137 | description | "\(name) gets the rating from \(donor.name)." | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:142 | description | "\(name) becomes a favourite." | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:184 | VoiceOver | "Keeps this food and merges the others into it." | | | |
| HealthTracker/Foods/MergeFoodsSheet.swift:206 | button | "Merge Foods…" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:63 | description | "Add to My Foods" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:75 | description | "Favourite" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:84 | description | "Canada" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:85 | description | "USDA Foundation" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:86 | description | "USDA SR Legacy" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:87 | description | "USDA Survey" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:95 | description | "Canadian Nutrient File, Health Canada" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:96 | description | "USDA FoodData Central, Foundation Foods" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:97 | description | "USDA FoodData Central, SR Legacy" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:98 | description | "USDA FoodData Central, Survey (FNDDS)" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:99 | description | "UK Composition of Foods Integrated Dataset (CoFID)" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:112 | description | "Canadian Nutrient File, Health Canada" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:113 | description | "\(citation) · food code \(code)" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:116 | description | "\(ReferenceDataset.fdcSurvey.localizedName) · food code \(code)" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:118 | description | "USDA FoodData Central" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:119 | description | "\(name) · FDC ID \(code)" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:121 | other | "CoFID \($0.version), \($0.publisher)" / "CoFID" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:122 | description | "\(name) · food code \(code)" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:129 | description | "UK figures exclude fibre." | | | |
| HealthTracker/Foods/ReferenceFoods.swift:143 | VoiceOver | "Source: \(dataset.localizedName)" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:168 | description | "Energy unknown" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:169 | description | "\(energy) per 100 g" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:185 | label | "Add to Favourites" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:207 | description | "Reference Foods" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:209 | description | "Foods from Health Canada, USDA and UK data. Using one adds it to your foods." | | | |
| HealthTracker/Foods/ReferenceFoods.swift:233 | label | "Source" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:243 | title | "Reference Food" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:249 | button | "Done" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:252 | button | "Add to My Foods" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:274 | header | "Nutrition per 100 g" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:275 | label | "Energy" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:296 | description | "No household measures. Log this food in grams." | | | |
| HealthTracker/Foods/ReferenceFoods.swift:304 | description | "Portions" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:308 | header | "Data Source" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:333 | button | "Add to My Foods" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:363 | label | "Source" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:376 | description | "Copied from a reference food. Your changes stay with your copy." | | | |
| HealthTracker/Foods/ReferenceFoods.swift:395 | label | "Publisher" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:396 | label | "Version" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:410 | button | "Website" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:421 | description | "Reference foods are for general information only and are not medical advice. Values are shown as published." | | | |
| HealthTracker/Foods/ReferenceFoods.swift:430 | title | "Food Data Sources" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:440 | label | "Publisher" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:441 | label | "Version" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:456 | button | "Website" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:459 | description | "\(source.name) (Barcodes)" | | | |
| HealthTracker/Foods/ReferenceFoods.swift:494 | button | "Food Data Sources" | | | |
| HealthTracker/Foods/StaleIngredientsWarning.swift:38 | description | "Check amount: \(names[0])" | | | |
| HealthTracker/Foods/StaleIngredientsWarning.swift:39 | description | "Check amounts: \(names.joined(separator: ", "))" | | | |

## Recipes

| Location | Kind | Current text | Verdict | New text | Rule |
| --- | --- | --- | --- | --- | --- |
| HealthTracker/Foods/RecipeEditor.swift:114 | title | "New Recipe" / "Edit Recipe" | | | |
| HealthTracker/Foods/RecipeEditor.swift:117 | button | "Cancel" | | | |
| HealthTracker/Foods/RecipeEditor.swift:120 | button | "Save" | | | |
| HealthTracker/Foods/RecipeEditor.swift:197 | label | "Name" | | | |
| HealthTracker/Foods/RecipeEditor.swift:199 | label | "Servings" | | | |
| HealthTracker/Foods/RecipeEditor.swift:200 | other | "Servings" | | | |
| HealthTracker/Foods/RecipeEditor.swift:203 | label | "Cooked Weight" | | | |
| HealthTracker/Foods/RecipeEditor.swift:205 | other | "Cooked Weight" | | | |
| HealthTracker/Foods/RecipeEditor.swift:211 | description | "How many servings the recipe makes. Weigh the finished dish to log portions in grams as well." | | | |
| HealthTracker/Foods/RecipeEditor.swift:220 | description | "This recipe contains itself through another recipe, so it can't be recalculated. Remove the recipe that contains it." | | | |
| HealthTracker/Foods/RecipeEditor.swift:228 | label | "No Ingredients" | | | |
| HealthTracker/Foods/RecipeEditor.swift:230 | description | "Add ingredients to see nutrition per serving." | | | |
| HealthTracker/Foods/RecipeEditor.swift:233 | button | "Add Ingredient" | | | |
| HealthTracker/Foods/RecipeEditor.swift:242 | button | "Add Ingredient" | | | |
| HealthTracker/Foods/RecipeEditor.swift:246 | description | "Ingredients" | | | |
| HealthTracker/Foods/RecipeEditor.swift:263 | VoiceOver | "Edits the amount" | | | |
| HealthTracker/Foods/RecipeEditor.swift:265 | button | "Edit Amount…" | | | |
| HealthTracker/Foods/RecipeEditor.swift:266 | button | "Move Up" | | | |
| HealthTracker/Foods/RecipeEditor.swift:268 | button | "Move Down" | | | |
| HealthTracker/Foods/RecipeEditor.swift:271 | button | "Remove" | | | |
| HealthTracker/Foods/RecipeEditor.swift:285 | description | "Nutrition per serving appears here as you add ingredients." | | | |
| HealthTracker/Foods/RecipeEditor.swift:288 | description | "Enter how many servings this recipe makes." | | | |
| HealthTracker/Foods/RecipeEditor.swift:293 | label | "Energy" | | | |
| HealthTracker/Foods/RecipeEditor.swift:294 | description | "Unknown" | | | |
| HealthTracker/Foods/RecipeEditor.swift:307 | description | "Nutrition per Serving" | | | |
| HealthTracker/Foods/RecipeEditor.swift:310 | description | "≥ means some ingredients don't list that nutrient, so the recipe has at least this much." | | | |
| HealthTracker/Foods/RecipeEditor.swift:444 | description | "This photo couldn't be read. Choose another one." | | | |
| HealthTracker/Foods/RecipeEditor.swift:494 | description | "New Recipe" / "Edit Recipe" | | | |
| HealthTracker/Foods/RecipeEditor.swift:521 | description | "Couldn't Save the Recipe" | | | |
| HealthTracker/Foods/RecipeEditor.swift:526 | description | "An ingredient contains this recipe. Remove it and try again." | | | |
| HealthTracker/Foods/RecipeEditor.swift:528 | description | "Give the recipe a name." | | | |
| HealthTracker/Foods/RecipeEditor.swift:530 | description | "Check the servings, cooked weight and ingredient amounts." | | | |
| HealthTracker/Foods/RecipeEditor.swift:532 | description | "This recipe was deleted, perhaps in another window." | | | |
| HealthTracker/Foods/RecipeEditor.swift:553 | description | "This amount can't be converted for this food. Choose another amount." | | | |
| HealthTracker/Foods/RecipeEditor.swift:564 | description | "From “\(importedLine)”" | | | |
| HealthTracker/Foods/RecipeEditor.swift:576 | description | "\(draft.label.name) (deleted)" | | | |
| HealthTracker/Foods/RecipeEditor.swift:643 | label | "Can't Add Ingredients" | | | |
| HealthTracker/Foods/RecipeEditor.swift:645 | description | "This recipe contains itself through another recipe. Remove that recipe from its ingredients first." | | | |
| HealthTracker/Foods/RecipeEditor.swift:649 | label | "No Foods" | | | |
| HealthTracker/Foods/RecipeEditor.swift:651 | description | "Recipes are made from your foods. Add one from its nutrition label, or search for common foods such as flour." | | | |
| HealthTracker/Foods/RecipeEditor.swift:653 | button | "New Food" | | | |
| HealthTracker/Foods/RecipeEditor.swift:666 | other | "Search Foods" | | | |
| HealthTracker/Foods/RecipeEditor.swift:667 | title | "Add Ingredient" | | | |
| HealthTracker/Foods/RecipePhotoSection.swift:39 | other | "Photo" | | | |
| HealthTracker/Foods/RecipePhotoSection.swift:40 | description | "recipe photo" | | | |
| HealthTracker/Foods/RecipePhotoSection.swift:57 | header | "Rating" | | | |
| HealthTracker/Foods/RecipePhotoSection.swift:61 | description | "How much you like this recipe" | | | |
| HealthTracker/Foods/RecipePhotoSection.swift:75 | button | "Remove Photo" | | | |
| HealthTracker/Foods/RecipePhotoSection.swift:78 | label | "No photo" | | | |
| HealthTracker/Foods/RecipePhotoSection.swift:84 | button | "Take Photo" / "Retake Photo" | | | |
| HealthTracker/Foods/RecipePhotoSection.swift:87 | button | "Choose from Library" / "Replace from Library" | | | |
| HealthTracker/Foods/RecipePhotoSection.swift:90 | button | "Remove Photo" | | | |
| HealthTracker/Foods/RecipePhotoSection.swift:102 | description | "Photo and Rating" | | | |
| HealthTracker/Foods/RecipePhotoSection.swift:130 | VoiceOver | "Recipe photo" | | | |
| HealthTracker/Foods/RecipePhotoSection.swift:165 | VoiceOver | "Rating" | | | |
| HealthTracker/Foods/RecipePhotoSection.swift:200 | description | "Not rated" | | | |
| HealthTracker/Foods/RecipePhotoSection.swift:201 | description | "\(rating) of \(RecipeRating.range.upperBound) stars" | | | |
| HealthTracker/RecipeImport/RecipePageLoader.swift:25 | description | "That isn't a web link. Enter a link that starts with https://, such as https://example.com/recipe." | | | |
| HealthTracker/RecipeImport/RecipePageLoader.swift:26 | description | "You're offline. Connect to the internet and try again." | | | |
| HealthTracker/RecipeImport/RecipePageLoader.swift:27 | description | "The page took too long to load. Try again, or try another link." | | | |
| HealthTracker/RecipeImport/RecipePageLoader.swift:28 | description | "The page wasn't found. Check the link and try again." | | | |
| HealthTracker/RecipeImport/RecipePageLoader.swift:29 | description | "The website didn't send the page (error \(status)). Try again later, or add photos of the recipe instead." | | | |
| HealthTracker/RecipeImport/RecipePageLoader.swift:30 | description | "That link isn't a web page. Try the link to the recipe's page." | | | |
| HealthTracker/RecipeImport/RecipePageLoader.swift:31 | description | "The page is too large to read. Try another link, or add photos of the recipe instead." | | | |
| HealthTracker/RecipeImport/RecipePageLoader.swift:32 | description | "The page couldn't be downloaded: \(message)" | | | |
| HealthTracker/RecipeImport/RecipePageLoader.swift:70 | other | "text/html,application/xhtml+xml;q=0.9,*/*;q=0.5" / "Accept" | | | |
| HealthTracker/RecipeImport/RecipePageLoader.swift:80 | other | "text/plain" | | | |

## Scanning

| Location | Kind | Current text | Verdict | New text | Rule |
| --- | --- | --- | --- | --- | --- |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:114 | other | "Scan Barcode" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:115 | other | "Check the Label" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:116 | other | "New Food from Photos" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:125 | button | "Cancel" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:129 | button | "No Barcode" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:134 | button | "Cancel" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:139 | button | "Save" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:143 | button | "Check Label" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:150 | button | "Cancel" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:153 | button | "Read Later" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:168 | button | "Use Sample Barcode" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:170 | button | "Use Unknown Barcode" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:178 | label | "Choose Photo of Barcode" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:183 | description | "Packages without a known barcode can still be added from photos of the label. They're read in the background." | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:187 | description | "Add a photo of the product that shows its barcode. Drop or paste it here, choose it from a folder, or take it with your iPhone using File > Import from iPhone." | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:190 | button | "Choose File…" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:193 | description | "Choose from Photos…" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:199 | label | "No barcode was found in that photo." | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:201 | button | "Add from Photos Instead" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:210 | label | "Name" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:213 | label | "Brand" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:215 | label | "Barcode" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:219 | label | "Source" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:226 | description | "Found" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:228 | description | "Save adds this food from a product database. Add a photo of the Nutrition Facts panel to check it: the label is read in the background, and anything that differs waits in To Review." | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:232 | other | "Nutrition Panel" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:241 | button | "Use Sample Photos" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:255 | label | "Barcode" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:260 | description | "Take a photo of the product's front and one of its Nutrition Facts panel. The label is read in the background; the new food waits in To Review for you to check and save." | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:265 | other | "Front" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:266 | other | "Nutrition Panel" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:275 | description | "\(reason.message) The photos will wait in To Review." | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:283 | button | "Open Settings" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:301 | button | "Remove" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:307 | button | "Take Photo" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:311 | button | "Choose File…" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:318 | label | "Choose from Library" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:470 | label | "Camera Access Is Off" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:473 | description | "Turn on camera access for HealthTracker in Settings to scan barcodes. You can still choose a photo of the barcode." | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:476 | button | "Open Settings" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:481 | description | "This device can't scan barcodes with the camera. Choose a photo of the barcode instead." | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:487 | VoiceOver | "Barcode scanner" | | | |
| HealthTracker/Scanning/BarcodeCaptureSheet.swift:491 | description | "Point the camera at the barcode." | | | |
| HealthTracker/Scanning/BarcodeSupport.swift:107 | label | "Barcode" | | | |
| HealthTracker/Scanning/BarcodeSupport.swift:114 | label | "Source" | | | |
| HealthTracker/Scanning/BarcodeSupport.swift:122 | description | "Scanning this barcode finds this food. Its values came from a product database and may be checked against the label." | | | |
| HealthTracker/Scanning/BarcodeSupport.swift:124 | description | "Scanning this barcode finds this food." | | | |
| HealthTracker/Scanning/CaptureSheet.swift:59 | button | "Use Sample Photos" | | | |
| HealthTracker/Scanning/CaptureSheet.swift:72 | title | "Scan Label" | | | |
| HealthTracker/Scanning/CaptureSheet.swift:75 | button | "Cancel" | | | |
| HealthTracker/Scanning/CaptureSheet.swift:214 | other | "Take a photo of the product's front, so the name and brand can be read. You can skip this." | | | |
| HealthTracker/Scanning/CaptureSheet.swift:215 | other | "Now take a photo of the Nutrition Facts panel. Fill the frame with it and avoid glare." | | | |
| HealthTracker/Scanning/CaptureSheet.swift:217 | description | "Step 1 of 2: Front" / "Step 2 of 2: Nutrition Panel" | | | |
| HealthTracker/Scanning/CaptureSheet.swift:226 | button | "Retake" | | | |
| HealthTracker/Scanning/CaptureSheet.swift:230 | button | "Take Photo" | | | |
| HealthTracker/Scanning/CaptureSheet.swift:234 | label | "Choose from Library" | | | |
| HealthTracker/Scanning/CaptureSheet.swift:245 | button | "Skip" / "Next" | | | |
| HealthTracker/Scanning/CaptureSheet.swift:248 | button | "Skip" / "Read Label" | | | |
| HealthTracker/Scanning/CaptureSheet.swift:273 | other | "Add a photo of the product's front and one of its Nutrition Facts panel. Use the buttons under each one to choose a file, choose from Photos, or take a photo with a camera or your iPhone. You can also drop or paste photos here, or use File > Import from iPhone or iPad." | | | |
| HealthTracker/Scanning/CaptureSheet.swift:274 | other | "Add a photo of the product's front and one of its Nutrition Facts panel. Use the buttons under each one to choose a file or choose from Photos. You can also drop or paste photos here, or use File > Import from iPhone or iPad. To take photos here, connect a camera or bring your iPhone close to this Mac, then open Scan Label again." | | | |
| HealthTracker/Scanning/CaptureSheet.swift:277 | description | "Front" / "front photo" | | | |
| HealthTracker/Scanning/CaptureSheet.swift:278 | description | "Nutrition Panel" / "nutrition panel photo" | | | |
| HealthTracker/Scanning/CaptureSheet.swift:281 | button | "Swap Front and Panel" | | | |
| HealthTracker/Scanning/CaptureSheet.swift:297 | description | "This file isn't a photo HealthTracker can read." | | | |
| HealthTracker/Scanning/CaptureSheet.swift:331 | button | "Read Label" | | | |
| HealthTracker/Scanning/LabelScanService.swift:98 | description | "The label hasn't been read yet. Fill in the form from the photos." | | | |
| HealthTracker/Scanning/LabelScanService.swift:115 | other | "Base" | | | |
| HealthTracker/Scanning/LabelScanService.swift:170 | other | "Dole" | | | |
| HealthTracker/Scanning/LabelScanService.swift:171 | other | "Pineapple Passion" | | | |
| HealthTracker/Scanning/LabelScanService.swift:172 | other | "Mango Cocktail" | | | |
| HealthTracker/Scanning/LabelScanService.swift:173 | other | "340 mL" | | | |
| HealthTracker/Scanning/LabelScanService.swift:186 | other | "Nutrition Facts" / "Per can (340 mL)" / "Calories 150" | | | |
| HealthTracker/Scanning/LabelScanService.swift:187 | other | "Fat 0 g" / "Carbohydrate 35 g" / "Sugars 33 g" | | | |
| HealthTracker/Scanning/LabelScanService.swift:188 | other | "Protein 0.3 g" / "Sodium 10 mg" / "Potassium 75 mg" | | | |
| HealthTracker/Scanning/LabelScanService.swift:209 | other | "Helvetica" | | | |
| HealthTracker/Scanning/LabelScanService.swift:243 | other | "Pineapple Passion Mango Cocktail" | | | |
| HealthTracker/Scanning/LabelScanService.swift:244 | other | "Dole" | | | |
| HealthTracker/Scanning/LabelScanService.swift:245 | other | "340 mL" | | | |
| HealthTracker/Scanning/LabelScanService.swift:246 | other | "Per can (340 mL)" | | | |
| HealthTracker/Scanning/LabelScanService.swift:248 | other | "Calories" | | | |
| HealthTracker/Scanning/LabelScanService.swift:249 | other | "Fat / Lipides" | | | |
| HealthTracker/Scanning/LabelScanService.swift:250 | other | "Carbohydrate / Glucides" | | | |
| HealthTracker/Scanning/LabelScanService.swift:251 | other | "Sugars / Sucres" | | | |
| HealthTracker/Scanning/LabelScanService.swift:252 | other | "Protein / Protéines" | | | |
| HealthTracker/Scanning/LabelScanService.swift:253 | other | "Sodium" | | | |
| HealthTracker/Scanning/LabelScanService.swift:273 | description | "1 serving" | | | |
| HealthTracker/Scanning/MacCamera.swift:23 | title | "Take Photo" | | | |
| HealthTracker/Scanning/MacCamera.swift:42 | VoiceOver | "Camera preview" | | | |
| HealthTracker/Scanning/MacCamera.swift:55 | button | "Cancel" | | | |
| HealthTracker/Scanning/MacCamera.swift:60 | label | "Camera" | | | |
| HealthTracker/Scanning/MacCamera.swift:70 | button | "Take Photo" | | | |
| HealthTracker/Scanning/MacCamera.swift:78 | button | "Retake" | | | |
| HealthTracker/Scanning/MacCamera.swift:82 | button | "Use Photo" | | | |
| HealthTracker/Scanning/PendingScanRunner.swift:116 | other | "Read label" | | | |
| HealthTracker/Scanning/PendingScanRunner.swift:138 | description | "Label Read" | | | |
| HealthTracker/Scanning/PendingScanRunner.swift:140 | description | "\(name) is ready to review in Foods." | | | |
| HealthTracker/Scanning/PendingScanRunner.swift:142 | description | "A scanned label is ready to review in Foods." | | | |
| HealthTracker/Scanning/PendingScanRunner.swift:144 | other | "pending-scan-\(UUID().uuidString)" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:26 | description | "To Review (\(scans.count))" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:83 | description | "Reading the label…" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:86 | description | "Scanning on another device" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:92 | description | "The label couldn't be read" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:102 | description | "The label matches" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:105 | description | "Check the label" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:107 | description | "1 difference to check" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:109 | description | "\(count) differences to check" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:113 | description | "Waiting for the food to sync" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:116 | description | "The label couldn't be read" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:121 | description | "New food, ready to check" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:124 | description | "Fill in from the photos" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:135 | description | "Barcode \(gtin.displayCode)" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:136 | description | "Scanned Label" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:173 | description | "New Food" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:254 | label | "Food" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:256 | label | "Brand" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:260 | other | "The scanned label agrees with the saved values." | | | |
| HealthTracker/Scanning/PendingScansSection.swift:261 | other | "The scanned label differs from the saved values. Apply updates the values the scan read and keeps the rest; logged entries keep the values they were logged with." | | | |
| HealthTracker/Scanning/PendingScansSection.swift:280 | description | "The scan didn't read these. Apply keeps the saved values." | | | |
| HealthTracker/Scanning/PendingScansSection.swift:284 | header | "New Serving Sizes" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:294 | other | "The label's values couldn't be compared, because its serving has no weight or volume. Apply isn't available, because the saved values the scan didn't read can't be converted to that serving. Check the photos and edit the food instead." | | | |
| HealthTracker/Scanning/PendingScansSection.swift:295 | other | "The label's values couldn't be compared, because its serving has no weight or volume. Check the photos." | | | |
| HealthTracker/Scanning/PendingScansSection.swift:301 | description | "This scan can't be compared with the food." | | | |
| HealthTracker/Scanning/PendingScansSection.swift:308 | title | "Check Label" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:311 | button | "Close" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:315 | button | "Hide Photos" / "Show Photos" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:322 | button | "Dismiss" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:326 | button | "Apply" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:331 | alert | "Update \(scan.food?.name ?? "")?" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:332 | button | "Apply Scanned Label" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:335 | description | "The food takes the scanned values and serving, and keeps the values the scan didn't read. Recipes using it are recalculated; logged entries don't change." | | | |
| HealthTracker/Scanning/PendingScansSection.swift:353 | description | "Per 100 g: Saved → Scanned" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:354 | description | "Per 100 ml: Saved → Scanned" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:355 | description | "Saved → Scanned" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:361 | description | "Per 100 g: Not Read, Kept" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:362 | description | "Per 100 ml: Not Read, Kept" | | | |
| HealthTracker/Scanning/PendingScansSection.swift:363 | description | "Not Read, Kept" | | | |
| HealthTracker/Scanning/PhotoSlotSection.swift:46 | menu | "Replace" | | | |
| HealthTracker/Scanning/PhotoSlotSection.swift:48 | VoiceOver | "Replace the \(accessibilityName)" | | | |
| HealthTracker/Scanning/PhotoSlotSection.swift:50 | button | "Remove" | | | |
| HealthTracker/Scanning/PhotoSlotSection.swift:51 | VoiceOver | "Remove the \(accessibilityName)" | | | |
| HealthTracker/Scanning/PhotoSlotSection.swift:56 | description | "No photo" | | | |
| HealthTracker/Scanning/PhotoSlotSection.swift:74 | button | "Choose File…" | | | |
| HealthTracker/Scanning/PhotoSlotSection.swift:75 | VoiceOver | "Choose a file for the \(accessibilityName)" | | | |
| HealthTracker/Scanning/PhotoSlotSection.swift:77 | button | "Choose from Photos…" | | | |
| HealthTracker/Scanning/PhotoSlotSection.swift:78 | VoiceOver | "Choose the \(accessibilityName) from Photos" | | | |
| HealthTracker/Scanning/PhotoSlotSection.swift:81 | button | "Take Photo…" | | | |
| HealthTracker/Scanning/PhotoSlotSection.swift:82 | VoiceOver | "Take the \(accessibilityName) with a camera" | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:61 | description | "Possible Duplicate" | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:64 | description | "This scan looks like a food you already have. Use that food, update it from this scan, or save the scan as a new food." | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:67 | description | "Update “\($0.name)”?" | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:71 | button | "Update" | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:77 | button | "Cancel" | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:85 | description | "Replaces the nutrition and photo of \(food.name). Its name stays the same, and past log entries don't change." | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:86 | description | "Replaces the nutrition of \(food.name). Its name and photo stay the same, and past log entries don't change." | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:125 | button | "Use Existing" | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:126 | VoiceOver | "Use Existing: \(food.name)" | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:128 | button | "Update Existing" | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:129 | VoiceOver | "Update Existing: \(food.name)" | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:145 | description | "Same name and brand" | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:146 | description | "Same name" | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:147 | description | "Similar name, same brand" | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:148 | description | "Similar name" | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:152 | description | "same nutrition" | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:154 | description | "nutrition within \(difference.formatted(.percent.precision(.fractionLength(0)).rounded(rule: .up)))" | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:156 | description | "most nutrition values match" | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:158 | description | "different nutrition" | | | |
| HealthTracker/Scanning/PossibleDuplicateSection.swift:160 | description | "nutrition can't be compared" | | | |
| HealthTracker/Scanning/ScanReviewSheet.swift:28 | description | "New Food" | | | |
| HealthTracker/Scanning/ScanReviewSheet.swift:44 | other | "Reading the label…" | | | |
| HealthTracker/Scanning/ScanReviewSheet.swift:49 | button | "Cancel" | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelLabelReader.swift:7 | other | "The product and nutrition facts read from a food package" | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelLabelReader.swift:37 | other | "One row of a nutrition facts table" | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelLabelReader.swift:99 | other | "Read this food package. \(text)" | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelLabelReader.swift:100 | other | "product front" | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelLabelReader.swift:101 | other | "nutrition panel" | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelLabelReader.swift:107 | other | "Transcribe the product name, brand, net quantity and the whole nutrition facts table, row by row with amounts and units." | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelLabelReader.swift:108 | other | "product front" | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelLabelReader.swift:109 | other | "nutrition panel" | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelLabelReader.swift:113 | other | "Read this food package from its transcription.\nTranscription:\n\(transcript)\n\(text)" | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelLabelReader.swift:121 | other | "Read this food package from its OCR text. \(text)" | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelLabelReader.swift:156 | other | "Nutrition table rows from OCR:\n\(rows)" | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelLabelReader.swift:158 | other | "Nutrition panel text from OCR:\n\(input.panelText.transcript)" | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelLabelReader.swift:162 | other | "Product front text from OCR, largest type first:\n\(lines)" | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelRecipeReader.swift:8 | other | "A recipe's title, yield and ingredient list, copied from a cookbook page or web page" | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelRecipeReader.swift:78 | other | "Read this recipe. \(text)" | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelRecipeReader.swift:79 | other | "recipe page" | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelRecipeReader.swift:85 | other | "Transcribe the recipe's title, yield and whole ingredient list, line by line with quantities and units." | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelRecipeReader.swift:86 | other | "recipe page" | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelRecipeReader.swift:90 | other | "Read this recipe from its transcription.\nTranscription:\n\(transcript)\n\(text)" | | | |
| Packages/LabelScanning/Sources/LabelScanning/FoundationModelRecipeReader.swift:99 | other | "Read this recipe. \(text)" | | | |
| Packages/LabelScanning/Sources/LabelScanning/LabelScanner.swift:117 | description | "No photos to scan." | | | |
| Packages/LabelScanning/Sources/LabelScanning/LabelScanner.swift:144 | description | "The label couldn't be read: \($0.localizedDescription)" | | | |
| Packages/LabelScanning/Sources/LabelScanning/LabelScanner.swift:145 | description | "The label couldn't be read." | | | |
| Packages/LabelScanning/Sources/LabelScanning/ModelSelection.swift:21 | description | "This device doesn't support Apple Intelligence, so the label wasn't read. Fill in the form from the photos." | | | |
| Packages/LabelScanning/Sources/LabelScanning/ModelSelection.swift:22 | description | "Apple Intelligence is turned off, so the label wasn't read. Turn it on in Settings, or fill in the form from the photos." | | | |
| Packages/LabelScanning/Sources/LabelScanning/ModelSelection.swift:23 | description | "Apple Intelligence is still getting ready, so the label wasn't read. Try again later, or fill in the form from the photos." | | | |
| Packages/LabelScanning/Sources/LabelScanning/ModelSelection.swift:24 | description | "Apple Intelligence isn't available right now, so the label wasn't read. Fill in the form from the photos." | | | |
| Packages/LabelScanning/Sources/LabelScanning/RecipeScanner.swift:40 | description | "There was no recipe text to read." | | | |
| Packages/LabelScanning/Sources/LabelScanning/RecipeScanner.swift:84 | description | "No photos to read." | | | |
| Packages/LabelScanning/Sources/LabelScanning/RecipeScanner.swift:95 | description | "There was no recipe text to read." | | | |
| Packages/LabelScanning/Sources/LabelScanning/RecipeScanner.swift:116 | description | "The recipe couldn't be read: \($0.localizedDescription)" | | | |
| Packages/LabelScanning/Sources/LabelScanning/RecipeScanner.swift:117 | description | "The recipe couldn't be read." | | | |

## Recipe Import

| Location | Kind | Current text | Verdict | New text | Rule |
| --- | --- | --- | --- | --- | --- |
| HealthTracker/RecipeImport/RecipeImportReview.swift:76 | button | "Open Settings" | | | |
| HealthTracker/RecipeImport/RecipeImportReview.swift:101 | description | "Choose a food" | | | |
| HealthTracker/RecipeImport/RecipeImportReview.swift:114 | VoiceOver | "\(item.text). Needs a food." | | | |
| HealthTracker/RecipeImport/RecipeImportReview.swift:115 | VoiceOver | "Chooses the food for this line" | | | |
| HealthTracker/RecipeImport/RecipeImportReview.swift:117 | button | "Remove" | | | |
| HealthTracker/RecipeImport/RecipeImportReview.swift:120 | VoiceOver | "Remove \(item.text)" | | | |
| HealthTracker/RecipeImport/RecipeImportReview.swift:124 | button | "Choose Food…" | | | |
| HealthTracker/RecipeImport/RecipeImportReview.swift:126 | button | "Remove" | | | |
| HealthTracker/RecipeImport/RecipeImportReview.swift:133 | description | "Needs a Food" | | | |
| HealthTracker/RecipeImport/RecipeImportReview.swift:135 | description | "Choose a food for each line, or remove it. You can save once every line has a food." | | | |
| HealthTracker/RecipeImport/RecipeImportReview.swift:148 | header | "Method" | | | |
| HealthTracker/RecipeImport/RecipeImportReview.swift:149 | label | "Method" / "Steps for making this recipe" | | | |
| HealthTracker/RecipeImport/RecipeImportReview.swift:154 | label | "Link" | | | |
| HealthTracker/RecipeImport/RecipeImportReview.swift:164 | label | "Open Link" | | | |
| HealthTracker/RecipeImport/RecipeImportReview.swift:169 | description | "Source" | | | |
| HealthTracker/RecipeImport/RecipeImportReview.swift:172 | description | "Enter a web link, such as https://example.com/recipe." | | | |
| HealthTracker/RecipeImport/RecipeImportService.swift:57 | description | "No recipe found on this page. Some sites build their pages in ways HealthTracker can't read. Try another link, add photos of the recipe, or start an empty recipe." | | | |
| HealthTracker/RecipeImport/RecipeImportService.swift:58 | description | "No ingredients were found in these photos. Try clearer photos of the ingredient list, or start an empty recipe." | | | |
| HealthTracker/RecipeImport/RecipeImportService.swift:207 | description | "Imported from \(host). Check everything before you save." | | | |
| HealthTracker/RecipeImport/RecipeImportService.swift:210 | description | "Read from 1 photo. Check everything before you save." | | | |
| HealthTracker/RecipeImport/RecipeImportService.swift:211 | description | "Read from \(count) photos. Check everything before you save." | | | |
| HealthTracker/RecipeImport/RecipeImportService.swift:215 | description | "only lines that start with an amount were read. Add any ingredients that are missing." | | | |
| HealthTracker/RecipeImport/RecipeImportService.swift:220 | description | "This device doesn't support Apple Intelligence, so \(partial)" | | | |
| HealthTracker/RecipeImport/RecipeImportService.swift:222 | description | "Apple Intelligence is turned off, so \(partial) To read whole recipes, turn it on in Settings." | | | |
| HealthTracker/RecipeImport/RecipeImportService.swift:225 | description | "Apple Intelligence is still getting ready, so \(partial)" | | | |
| HealthTracker/RecipeImport/RecipeImportService.swift:227 | description | "Apple Intelligence isn't available right now, so \(partial)" | | | |
| HealthTracker/RecipeImport/RecipeImportService.swift:229 | description | "Apple Intelligence couldn't read the recipe, so \(partial)" | | | |
| HealthTracker/RecipeImport/RecipeImportService.swift:233 | description | "1 line needs a food. Choose one, or remove the line." | | | |
| HealthTracker/RecipeImport/RecipeImportService.swift:235 | description | "\(unmatched) lines need a food. Choose one for each, or remove the line." | | | |
| HealthTracker/RecipeImport/RecipeImportService.swift:238 | description | "The recipe says “\(recipe.yield)”, so servings is set to \(servings.formatted()). Change it if you make more." | | | |
| HealthTracker/RecipeImport/RecipeImportService.swift:240 | description | "The recipe doesn't say how many servings it makes. Enter them below." | | | |
| HealthTracker/RecipeImport/RecipeImportService.swift:243 | description | "No method was found. Paste it into Method to keep it with the recipe." | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:62 | title | "Import Recipe" | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:65 | button | "Cancel" | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:147 | label | "Link" | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:163 | button | "Import" | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:168 | description | "From a Web Page" | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:171 | description | "Enter a web link, such as https://example.com/recipe." | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:175 | description | "HealthTracker downloads only this page, and reads its recipe on this device." | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:188 | description | "No photos" | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:200 | VoiceOver | "Photo \(index + 1)" | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:202 | button | "Remove" | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:204 | VoiceOver | "Remove photo \(index + 1)" | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:212 | label | "Some files aren't photos HealthTracker can read." | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:216 | button | "Use Sample Photos" | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:220 | button | "Take Photo…" | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:223 | button | "Choose from Photos…" | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:225 | button | "Choose Files…" | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:227 | button | "Read Photos" | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:231 | description | "From Photos" | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:234 | description | "Add the pages with the ingredients and the method, in order. You can also drop or paste photos or a link here, or use File > Import from iPhone or iPad. Photos are read on this Mac and aren't kept." | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:236 | description | "Add the pages with the ingredients and the method, in order. Photos are read on this device and aren't kept." | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:251 | button | "Try Again" | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:254 | button | "Start an Empty Recipe" | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:263 | description | "Reading recipe…" | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:265 | description | "This happens on this device and can take a moment." | | | |
| HealthTracker/RecipeImport/RecipeImportSheet.swift:268 | button | "Cancel" | | | |

## Inspector

| Location | Kind | Current text | Verdict | New text | Rule |
| --- | --- | --- | --- | --- | --- |
| HealthTracker/Inspector/InspectorPane.swift:42 | label | "Nothing Selected" | | | |
| HealthTracker/Inspector/InspectorPane.swift:57 | label | "\(count) Items Selected" | | | |
| HealthTracker/Inspector/InspectorPane.swift:59 | description | "Select one item to see its details." | | | |
| HealthTracker/Inspector/SectionInspector.swift:124 | label | "Hide Inspector" / "Show Inspector" | | | |
| HealthTracker/Inspector/SectionInspector.swift:126 | help | "Hide Inspector" / "Show Inspector" | | | |

## Trends

| Location | Kind | Current text | Verdict | New text | Rule |
| --- | --- | --- | --- | --- | --- |
| HealthTracker/Trends/TrendCards.swift:101 | description | "Week of \(date.formatted(.dateTime.day().month(.abbreviated)))" | | | |
| HealthTracker/Trends/TrendCards.swift:130 | other | "Inspected" | | | |
| HealthTracker/Trends/TrendCards.swift:221 | label | "No Weights" | | | |
| HealthTracker/Trends/TrendCards.swift:223 | description | "Record your weight, or connect Apple Health, to see your trend." | | | |
| HealthTracker/Trends/TrendCards.swift:230 | label | "No Recent Weights" | | | |
| HealthTracker/Trends/TrendCards.swift:232 | description | "No weigh-ins \(report.range.periodPhrase)." | | | |
| HealthTracker/Trends/TrendCards.swift:240 | description | "Trend \(report.range.periodPhrase)" | | | |
| HealthTracker/Trends/TrendCards.swift:246 | description | "Weekly average" / "Weigh-ins" | | | |
| HealthTracker/Trends/TrendCards.swift:250 | description | "Trend" | | | |
| HealthTracker/Trends/TrendCards.swift:259 | button | "New Weight Entry" | | | |
| HealthTracker/Trends/TrendCards.swift:269 | other | "Date" | | | |
| HealthTracker/Trends/TrendCards.swift:270 | other | "Weight" | | | |
| HealthTracker/Trends/TrendCards.swift:280 | other | "Date" | | | |
| HealthTracker/Trends/TrendCards.swift:281 | other | "Weight" | | | |
| HealthTracker/Trends/TrendCards.swift:282 | other | "Series" / "Trend" | | | |
| HealthTracker/Trends/TrendCards.swift:287 | VoiceOver | "Trend, \(point.bucket.title)" | | | |
| HealthTracker/Trends/TrendCards.swift:294 | other | "Selected" | | | |
| HealthTracker/Trends/TrendCards.swift:303 | VoiceOver | "Weight trend" | | | |
| HealthTracker/Trends/TrendCards.swift:314 | description | "Average \(readings)" | | | |
| HealthTracker/Trends/TrendCards.swift:317 | description | "Trend \(unit.format(kilograms: trend))" | | | |
| HealthTracker/Trends/TrendCards.swift:326 | description | "Trend down \(amount) \(report.range.periodPhrase)" | | | |
| HealthTracker/Trends/TrendCards.swift:328 | description | "Trend up \(amount) \(report.range.periodPhrase)" | | | |
| HealthTracker/Trends/TrendCards.swift:330 | description | "Trend unchanged \(report.range.periodPhrase)" | | | |
| HealthTracker/Trends/TrendCards.swift:351 | description | "Calories" | | | |
| HealthTracker/Trends/TrendCards.swift:355 | description | "Eaten" | | | |
| HealthTracker/Trends/TrendCards.swift:357 | description | "Budget" | | | |
| HealthTracker/Trends/TrendCards.swift:358 | description | "Goal" | | | |
| HealthTracker/Trends/TrendCards.swift:365 | description | "Set a calorie goal to compare." | | | |
| HealthTracker/Trends/TrendCards.swift:378 | description | "Set Goal…" | | | |
| HealthTracker/Trends/TrendCards.swift:381 | button | "Set Goal…" | | | |
| HealthTracker/Trends/TrendCards.swift:393 | other | "Date" | | | |
| HealthTracker/Trends/TrendCards.swift:394 | other | "Eaten" | | | |
| HealthTracker/Trends/TrendCards.swift:397 | VoiceOver | "Eaten, \(point.bucket.title)" | | | |
| HealthTracker/Trends/TrendCards.swift:402 | other | "Date" | | | |
| HealthTracker/Trends/TrendCards.swift:403 | other | "Energy" | | | |
| HealthTracker/Trends/TrendCards.swift:404 | other | "Series" / "Budget" | | | |
| HealthTracker/Trends/TrendCards.swift:410 | VoiceOver | "Budget, \(point.bucket.title)" | | | |
| HealthTracker/Trends/TrendCards.swift:415 | other | "Date" | | | |
| HealthTracker/Trends/TrendCards.swift:416 | other | "Energy" | | | |
| HealthTracker/Trends/TrendCards.swift:417 | other | "Series" / "Goal" | | | |
| HealthTracker/Trends/TrendCards.swift:422 | VoiceOver | "Goal, \(point.bucket.title)" | | | |
| HealthTracker/Trends/TrendCards.swift:429 | other | "Selected" | | | |
| HealthTracker/Trends/TrendCards.swift:437 | VoiceOver | "Calories eaten against budget" | | | |
| HealthTracker/Trends/TrendCards.swift:446 | description | "\(unit.format(kilocalories: eaten)) of \(unit.format(kilocalories: budget))" | | | |
| HealthTracker/Trends/TrendCards.swift:452 | description | "Only today is logged so far" | | | |
| HealthTracker/Trends/TrendCards.swift:455 | description | "Average eaten per logged day" | | | |
| HealthTracker/Trends/TrendCards.swift:457 | description | "Average per day · On budget \(summary.daysOnBudget) of \(summary.daysWithBudget) days" | | | |
| HealthTracker/Trends/TrendCards.swift:463 | description | "Eaten \(unit.format(kilocalories: $0))" / "Nothing logged" | | | |
| HealthTracker/Trends/TrendCards.swift:465 | description | "Budget \(unit.format(kilocalories: budget))" | | | |
| HealthTracker/Trends/TrendCards.swift:468 | description | "Goal \(unit.format(kilocalories: goal))" | | | |
| HealthTracker/Trends/TrendCards.swift:479 | description | "Protein" | | | |
| HealthTracker/Trends/TrendCards.swift:480 | description | "Carbohydrate" | | | |
| HealthTracker/Trends/TrendCards.swift:481 | description | "Fat" | | | |
| HealthTracker/Trends/TrendCards.swift:525 | description | "Macros" | | | |
| HealthTracker/Trends/TrendCards.swift:535 | description | "≥ marks days where some foods don’t list that macro, so the amount is at least this much." | | | |
| HealthTracker/Trends/TrendCards.swift:554 | other | "Date" | | | |
| HealthTracker/Trends/TrendCards.swift:555 | other | "Grams" | | | |
| HealthTracker/Trends/TrendCards.swift:556 | other | "Macro" | | | |
| HealthTracker/Trends/TrendCards.swift:571 | other | "Date" | | | |
| HealthTracker/Trends/TrendCards.swift:572 | other | "Grams" | | | |
| HealthTracker/Trends/TrendCards.swift:587 | other | "Selected" | | | |
| HealthTracker/Trends/TrendCards.swift:595 | VoiceOver | "Protein, carbohydrate and fat in grams" | | | |
| HealthTracker/Trends/TrendCards.swift:605 | description | "Average share of calories" | | | |
| HealthTracker/Trends/TrendCards.swift:634 | other | "\(macro.title) \((report.macros.shares[macro] ?? 0).formatted(.percent.precision(.fractionLength(0))))" | | | |
| HealthTracker/Trends/TrendsInspector.swift:67 | description | "Today" | | | |
| HealthTracker/Trends/TrendsInspector.swift:71 | description | "Daily averages, not counting today" | | | |
| HealthTracker/Trends/TrendsInspector.swift:72 | description | "Daily averages" | | | |
| HealthTracker/Trends/TrendsInspector.swift:81 | label | "Previous Week" / "Previous Day" | | | |
| HealthTracker/Trends/TrendsInspector.swift:84 | help | "Previous Week" / "Previous Day" | | | |
| HealthTracker/Trends/TrendsInspector.swift:90 | label | "Next Week" / "Next Day" | | | |
| HealthTracker/Trends/TrendsInspector.swift:93 | help | "Next Week" / "Next Day" | | | |
| HealthTracker/Trends/TrendsInspector.swift:106 | header | "Calories" | | | |
| HealthTracker/Trends/TrendsInspector.swift:107 | label | "Eaten" | | | |
| HealthTracker/Trends/TrendsInspector.swift:108 | description | "Nothing logged" | | | |
| HealthTracker/Trends/TrendsInspector.swift:112 | label | "Budget" | | | |
| HealthTracker/Trends/TrendsInspector.swift:115 | label | "Goal" | | | |
| HealthTracker/Trends/TrendsInspector.swift:126 | description | "Macros" | | | |
| HealthTracker/Trends/TrendsInspector.swift:129 | description | "≥ means some of the week's foods don't list that macro, so the average is at least this much." | | | |
| HealthTracker/Trends/TrendsInspector.swift:141 | description | "None" | | | |
| HealthTracker/Trends/TrendsInspector.swift:146 | label | "Trend" | | | |
| HealthTracker/Trends/TrendsInspector.swift:152 | description | "Average" | | | |
| HealthTracker/Trends/TrendsInspector.swift:153 | description | "Weigh-ins" / "Weigh-in" | | | |
| HealthTracker/Trends/TrendsInspector.swift:182 | other | "Nothing logged on this day." | | | |
| HealthTracker/Trends/TrendsInspector.swift:183 | other | "≥ means some of this day's foods don't list that nutrient, so the total is at least this much." | | | |
| HealthTracker/Trends/TrendsView.swift:137 | label | "Range" | | | |
| HealthTracker/Trends/TrendsView.swift:163 | other | "Couldn’t Load Trends" | | | |
| HealthTracker/Trends/TrendsView.swift:165 | description | "Your data couldn’t be read. Try again after restarting HealthTracker." | | | |
| HealthTracker/Trends/TrendsView.swift:217 | description | "Calories and Macros" | | | |
| HealthTracker/Trends/TrendsView.swift:219 | label | "No Meals Logged" | | | |
| HealthTracker/Trends/TrendsView.swift:221 | description | "Nothing was logged \(range.periodPhrase). Log what you eat to see calories and macros over time." | | | |
| HealthTracker/Trends/TrendsView.swift:223 | button | "Log a Meal" | | | |
| HealthTracker/Trends/TrendsView.swift:234 | description | "Week" | | | |
| HealthTracker/Trends/TrendsView.swift:235 | description | "Month" | | | |
| HealthTracker/Trends/TrendsView.swift:236 | description | "6 Months" | | | |
| HealthTracker/Trends/TrendsView.swift:237 | description | "Year" | | | |
| HealthTracker/Trends/TrendsView.swift:244 | description | "in the past week" | | | |
| HealthTracker/Trends/TrendsView.swift:245 | description | "in the past 30 days" | | | |
| HealthTracker/Trends/TrendsView.swift:246 | description | "in the past 6 months" | | | |
| HealthTracker/Trends/TrendsView.swift:247 | description | "in the past year" | | | |

## Weight

| Location | Kind | Current text | Verdict | New text | Rule |
| --- | --- | --- | --- | --- | --- |
| HealthTracker/Weight/WeightForm.swift:28 | label | "Weight" | | | |
| HealthTracker/Weight/WeightForm.swift:30 | other | "Weight" | | | |
| HealthTracker/Weight/WeightForm.swift:35 | label | "Time" | | | |
| HealthTracker/Weight/WeightForm.swift:36 | label | "Note" | | | |
| HealthTracker/Weight/WeightForm.swift:39 | title | "New Weight Entry" / "Edit Weight" | | | |
| HealthTracker/Weight/WeightForm.swift:42 | button | "Cancel" | | | |
| HealthTracker/Weight/WeightForm.swift:45 | button | "Save" | | | |
| HealthTracker/Weight/WeightInspector.swift:38 | description | "Apple Health" | | | |
| HealthTracker/Weight/WeightInspector.swift:42 | description | "From \(source)" | | | |
| HealthTracker/Weight/WeightInspector.swift:44 | label | "Weight" | | | |
| HealthTracker/Weight/WeightInspector.swift:45 | label | "Time" | | | |
| HealthTracker/Weight/WeightInspector.swift:47 | label | "Note" | | | |
| HealthTracker/Weight/WeightInspector.swift:49 | label | "Source" | | | |
| HealthTracker/Weight/WeightInspector.swift:62 | description | "To change or delete this weight, use the Health app." | | | |
| HealthTracker/Weight/WeightInspector.swift:64 | description | "This weight came from Apple Health on your iPhone. To change or delete it, use the Health app there." | | | |
| HealthTracker/Weight/WeightInspector.swift:118 | other | "Weight" | | | |
| HealthTracker/Weight/WeightInspector.swift:124 | description | "Weight" | | | |
| HealthTracker/Weight/WeightInspector.swift:129 | label | "Enter a weight above zero." | | | |
| HealthTracker/Weight/WeightInspector.swift:134 | label | "Time" | | | |
| HealthTracker/Weight/WeightInspector.swift:136 | label | "Note" | | | |
| HealthTracker/Weight/WeightInspector.swift:207 | description | "Change Weight" | | | |
| HealthTracker/Weight/WeightView.swift:43 | label | "No Weights" | | | |
| HealthTracker/Weight/WeightView.swift:45 | description | "Record your weight to track it over time." | | | |
| HealthTracker/Weight/WeightView.swift:55 | button | "New Weight Entry" | | | |
| HealthTracker/Weight/WeightView.swift:88 | other | "Select a weight to see or change it." | | | |
| HealthTracker/Weight/WeightView.swift:97 | button | "Edit…" | | | |
| HealthTracker/Weight/WeightView.swift:99 | button | "Delete" | | | |
| HealthTracker/Weight/WeightView.swift:183 | description | "From \(weight.healthSourceName ?? String(localized: "Apple Health"))" | | | |

## Settings

| Location | Kind | Current text | Verdict | New text | Rule |
| --- | --- | --- | --- | --- | --- |
| HealthTracker/Health/HealthSyncCoordinator.swift:32 | other | "Smart Scale" | | | |
| HealthTracker/Settings/DataSettingsSection.swift:41 | other | "Backup" | | | |
| HealthTracker/Settings/DataSettingsSection.swift:43 | description | "Nothing to export yet. Log a meal or a weight first." | | | |
| HealthTracker/Settings/DataSettingsSection.swift:44 | description | "Everything in one file you can restore later." | | | |
| HealthTracker/Settings/DataSettingsSection.swift:45 | other | "Export…" | | | |
| HealthTracker/Settings/DataSettingsSection.swift:46 | other | "Export Backup" | | | |
| HealthTracker/Settings/DataSettingsSection.swift:52 | other | "Spreadsheet" | | | |
| HealthTracker/Settings/DataSettingsSection.swift:54 | description | "Nothing to export yet." | | | |
| HealthTracker/Settings/DataSettingsSection.swift:55 | description | "Your food log and weights as CSV files." | | | |
| HealthTracker/Settings/DataSettingsSection.swift:56 | other | "Export…" | | | |
| HealthTracker/Settings/DataSettingsSection.swift:57 | other | "Export as CSV" | | | |
| HealthTracker/Settings/DataSettingsSection.swift:63 | other | "Restore" | | | |
| HealthTracker/Settings/DataSettingsSection.swift:64 | description | "Replace all data with a backup file." | | | |
| HealthTracker/Settings/DataSettingsSection.swift:65 | other | "Restore…" | | | |
| HealthTracker/Settings/DataSettingsSection.swift:66 | other | "Restore from Backup" | | | |
| HealthTracker/Settings/DataSettingsSection.swift:71 | other | "Previous Data" | | | |
| HealthTracker/Settings/DataSettingsSection.swift:73 | other | "Restore" | | | |
| HealthTracker/Settings/DataSettingsSection.swift:74 | other | "Restore Previous Data" | | | |
| HealthTracker/Settings/DataSettingsSection.swift:80 | other | "Fresh Start" | | | |
| HealthTracker/Settings/DataSettingsSection.swift:82 | description | "Nothing to erase." | | | |
| HealthTracker/Settings/DataSettingsSection.swift:83 | description | "Erase all foods, meals, goals, the weights you entered and Active Energy. A safety copy is saved first." | | | |
| HealthTracker/Settings/DataSettingsSection.swift:84 | other | "Erase…" | | | |
| HealthTracker/Settings/DataSettingsSection.swift:86 | other | "Fresh Start" | | | |
| HealthTracker/Settings/DataSettingsSection.swift:92 | description | "Data" | | | |
| HealthTracker/Settings/DataSettingsSection.swift:95 | description | "Backups are files you keep, in a folder on your Mac or in iCloud Drive. Display units aren’t included." | | | |
| HealthTracker/Settings/DataSettingsSection.swift:97 | description | "Backups are files you keep, in Files or iCloud Drive. Display units aren’t included." | | | |
| HealthTracker/Settings/DataSettingsSection.swift:108 | description | "Undoes a restore or Fresh Start. Available after you restore a backup or start fresh." | | | |
| HealthTracker/Settings/DataSettingsSection.swift:111 | description | "Undoes the last restore or Fresh Start." | | | |
| HealthTracker/Settings/DataSettingsSection.swift:113 | description | "Undoes the last restore or Fresh Start. Data from \(safetyBackupDate.formatted(date: .abbreviated, time: .shortened))." | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:33 | description | "Sample Data" | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:34 | description | "Replace all data with seven months of generated meals, weights and Active Energy." | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:45 | button | "Fill…" | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:48 | VoiceOver | "Fill with Sample Data" | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:52 | description | "Developer" | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:54 | description | "Shown in Debug builds only." | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:87 | alert | "Replace All Data with Sample Data?" | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:88 | button | "Fill with Sample Data" | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:92 | button | "Cancel" | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:116 | description | "To get your data back, use Fresh Start, then Restore Previous Data and choose the copy from before the sample data, then connect Apple Health again." | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:118 | description | "To get your data back, use Fresh Start, then Restore Previous Data and choose the copy from before the sample data." | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:124 | description | "All foods, meals, goals, the weights you entered and Active Energy are replaced. A safety copy is saved first. Apple Health sync is turned off on this device, so the sample data stays out of Health." | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:126 | description | "All foods, meals, goals, the weights you entered and Active Energy are replaced. A safety copy is saved first." | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:146 | description | "Couldn’t Turn Off Apple Health" | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:147 | description | "Sync with Apple Health couldn’t be turned off, so nothing was changed. Try again." | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:166 | description | "Nothing Changed" | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:167 | description | "HealthTracker couldn’t save a safety copy of your data, so it didn’t replace it." | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:170 | description | "Nothing Changed" | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:171 | description | "HealthTracker couldn’t erase your data, so it didn’t replace it." | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:188 | description | "Sample Data Added" | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:191 | description | "Couldn’t Add Sample Data" | | | |
| HealthTracker/Settings/DeveloperSettingsSection.swift:192 | description | "Your data was erased, but the sample data couldn’t be made. Restore Previous Data brings your data back." | | | |
| HealthTracker/Settings/GoalSettingsSection.swift:18 | label | "Daily Goal" | | | |
| HealthTracker/Settings/GoalSettingsSection.swift:20 | other | "Goal" | | | |
| HealthTracker/Settings/GoalSettingsSection.swift:26 | button | "Save Goal" | | | |
| HealthTracker/Settings/GoalSettingsSection.swift:30 | description | "Calorie Goal" | | | |
| HealthTracker/Settings/GoalSettingsSection.swift:32 | description | "A new goal applies from today. Past days keep the goal they had." | | | |
| HealthTracker/Settings/GoalSettingsSection.swift:36 | header | "Goal History" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:17 | label | "Apple Health" / "Syncs on iPhone and iPad" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:20 | description | "Apple Health" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:23 | description | "The Mac has no Health store. Connect Apple Health in HealthTracker on your iPhone or iPad: weights and Active Energy it reads from Health arrive on this Mac through iCloud, and what you log here is written to Health from there." | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:25 | description | "The Mac has no Health store. Connect Apple Health in HealthTracker on your iPhone or iPad. iCloud sync is off in this build, so Health data won't reach this Mac." | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:52 | label | "Apple Health" / "Not available on this device" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:56 | description | "Apple Health" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:58 | description | "HealthTracker reads weight and Active Energy from Health, and writes the weights and food you log. Health doesn't tell apps whether they may read, so a type without data shows “No data from Health”. To change access, open the Health app, tap your profile, then Apps > HealthTracker." | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:64 | label | "Status" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:72 | label | "Last Sync" / "Never" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:78 | button | "Sync Now" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:84 | button | "Connect Apple Health" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:99 | description | "Syncing…" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:100 | description | "Connected" / "Not connected" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:108 | description | "Not connected" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:110 | description | "Writing turned off in Health" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:113 | description | "No data from Health" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:115 | description | "Connected" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:135 | description | "First sync: removing deleted records…" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:136 | description | "First sync: writing to Health…" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:137 | description | "First sync: reading weights…" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:138 | description | "First sync: reading Active Energy…" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:146 | description | "Weight" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:147 | description | "Active Energy" | | | |
| HealthTracker/Settings/HealthSettingsSection.swift:148 | description | "Nutrition" | | | |
| HealthTracker/Settings/RemindersSettingsSection.swift:38 | label | "Time" | | | |
| HealthTracker/Settings/RemindersSettingsSection.swift:39 | VoiceOver | "\(reminder.name) time" | | | |
| HealthTracker/Settings/RemindersSettingsSection.swift:44 | description | "Reminders" | | | |
| HealthTracker/Settings/RemindersSettingsSection.swift:46 | description | "A reminder is skipped when that meal or the day's weight is already logged. Reminders are kept on this device only, and stop if HealthTracker isn't opened for 7 days." | | | |
| HealthTracker/Settings/RemindersSettingsSection.swift:54 | description | "Notifications are off for HealthTracker. Turn them on in Settings to get reminders." | | | |
| HealthTracker/Settings/RemindersSettingsSection.swift:61 | button | "Open Settings" | | | |
| HealthTracker/Settings/SettingsView.swift:24 | other | "General" | | | |
| HealthTracker/Settings/SettingsView.swift:28 | other | "Sync" | | | |
| HealthTracker/Settings/SettingsView.swift:32 | other | "Apple Health" | | | |
| HealthTracker/Settings/SettingsView.swift:36 | other | "Data" | | | |
| HealthTracker/Settings/SettingsView.swift:49 | other | "Food Data" | | | |
| HealthTracker/Settings/SettingsView.swift:71 | title | "Settings" | | | |
| HealthTracker/Settings/SettingsView.swift:74 | button | "Done" | | | |
| HealthTracker/Settings/SettingsView.swift:103 | header | "About" | | | |
| HealthTracker/Settings/SettingsView.swift:104 | label | "Version" | | | |
| HealthTracker/Settings/SettingsView.swift:107 | other | "Food Data Sources" | | | |
| HealthTracker/Settings/SettingsView.swift:119 | other | "CFBundleShortVersionString" | | | |
| HealthTracker/Settings/SyncSettingsSection.swift:15 | label | "iCloud Sync" / "Off" | | | |
| HealthTracker/Settings/SyncSettingsSection.swift:21 | description | "Data syncs through your private iCloud database. Sign in to iCloud in System Settings to sync." | | | |
| HealthTracker/Settings/SyncSettingsSection.swift:23 | description | "iCloud sync is off in this build." | | | |
| HealthTracker/Settings/SyncSettingsSection.swift:31 | description | "Checking…" | | | |
| HealthTracker/Settings/SyncSettingsSection.swift:34 | label | "iCloud Account" | | | |
| HealthTracker/Settings/SyncSettingsSection.swift:40 | description | "Unavailable" | | | |
| HealthTracker/Settings/SyncSettingsSection.swift:47 | description | "Signed in" | | | |
| HealthTracker/Settings/SyncSettingsSection.swift:48 | description | "No iCloud account" | | | |
| HealthTracker/Settings/SyncSettingsSection.swift:49 | description | "Restricted" | | | |
| HealthTracker/Settings/SyncSettingsSection.swift:50 | description | "Temporarily unavailable" | | | |
| HealthTracker/Settings/SyncSettingsSection.swift:51 | description | "Could not determine" | | | |
| HealthTracker/Settings/SyncSettingsSection.swift:52 | description | "Unknown" | | | |
| HealthTracker/Settings/UnitsSettingsSection.swift:11 | header | "Units" | | | |
| HealthTracker/Settings/UnitsSettingsSection.swift:12 | label | "Body Weight" | | | |
| HealthTracker/Settings/UnitsSettingsSection.swift:16 | label | "Energy" | | | |

## Backup

| Location | Kind | Current text | Verdict | New text | Rule |
| --- | --- | --- | --- | --- | --- |
| HealthTracker/Backup/BackupFlow.swift:138 | description | "Backup Exported" | | | |
| HealthTracker/Backup/BackupFlow.swift:139 | description | "Saved “\(url.lastPathComponent)”. Keep it somewhere safe, such as iCloud Drive or another disk." | | | |
| HealthTracker/Backup/BackupFlow.swift:254 | description | "No Previous Data" | | | |
| HealthTracker/Backup/BackupFlow.swift:255 | description | "A safety copy of your data is saved each time you restore a backup or start fresh. There isn’t one yet." | | | |
| HealthTracker/Backup/BackupFlow.swift:305 | description | "Backup Exported" / "Saved “\(name)”." | | | |
| HealthTracker/Backup/BackupFlow.swift:325 | description | "CSV Files Exported" | | | |
| HealthTracker/Backup/BackupFlow.swift:326 | description | "Saved \(names.map { "“\($0)”" }.formatted(.list(type: .and))) in “\(folder.lastPathComponent)”." | | | |
| HealthTracker/Backup/BackupFlow.swift:354 | description | "Couldn’t Open the File" | | | |
| HealthTracker/Backup/BackupFlow.swift:355 | description | "HealthTracker couldn’t read “\(name)”. If it’s in iCloud Drive, make sure it has downloaded, then try again." | | | |
| HealthTracker/Backup/BackupFlow.swift:363 | description | "Update HealthTracker First" | | | |
| HealthTracker/Backup/BackupFlow.swift:364 | description | "“\(name)” was saved by a newer version of HealthTracker, in a format this version can’t read. Update HealthTracker, then restore it." | | | |
| HealthTracker/Backup/BackupFlow.swift:368 | description | "Backup Is Damaged" | | | |
| HealthTracker/Backup/BackupFlow.swift:369 | description | "“\(name)” is a HealthTracker backup, but parts of it are missing or damaged, so it can’t be restored. Try another backup." | | | |
| HealthTracker/Backup/BackupFlow.swift:373 | description | "Not a HealthTracker Backup" | | | |
| HealthTracker/Backup/BackupFlow.swift:374 | description | "“\(name)” isn’t a HealthTracker backup. Choose a backup saved with Export Backup (a .htbackup file, or .json from an earlier version)." | | | |
| HealthTracker/Backup/BackupFlow.swift:397 | description | "Nothing to Export Yet" | | | |
| HealthTracker/Backup/BackupFlow.swift:398 | description | "Log a meal, a food or a weight first, then export." | | | |
| HealthTracker/Backup/BackupFlow.swift:404 | description | "Couldn’t Export" | | | |
| HealthTracker/Backup/BackupFlow.swift:405 | description | "HealthTracker couldn’t save the file. Try again, or choose another location." | | | |
| HealthTracker/Backup/DataCommands.swift:29 | button | "Export Backup…" | | | |
| HealthTracker/Backup/DataCommands.swift:32 | button | "Export as CSV…" | | | |
| HealthTracker/Backup/DataCommands.swift:36 | button | "Restore from Backup…" | | | |
| HealthTracker/Backup/DataCommands.swift:38 | button | "Restore Previous Data…" | | | |
| HealthTracker/Backup/DataCommands.swift:40 | button | "Fresh Start…" | | | |
| HealthTracker/Backup/FreshStartSheet.swift:31 | title | "Fresh Start" | | | |
| HealthTracker/Backup/FreshStartSheet.swift:54 | other | "Erasing…" | | | |
| HealthTracker/Backup/FreshStartSheet.swift:59 | label | "Data Erased" | | | |
| HealthTracker/Backup/FreshStartSheet.swift:67 | label | "Couldn’t Start Fresh" | | | |
| HealthTracker/Backup/FreshStartSheet.swift:79 | label | "Foods and recipes" | | | |
| HealthTracker/Backup/FreshStartSheet.swift:80 | label | "Meals and food entries" | | | |
| HealthTracker/Backup/FreshStartSheet.swift:81 | label | "Weights you entered" | | | |
| HealthTracker/Backup/FreshStartSheet.swift:82 | label | "Calorie goals" | | | |
| HealthTracker/Backup/FreshStartSheet.swift:83 | label | "Active Energy" | | | |
| HealthTracker/Backup/FreshStartSheet.swift:85 | description | "Erased" | | | |
| HealthTracker/Backup/FreshStartSheet.swift:87 | description | "Weights from Apple Health stay, and settings such as display units are kept." | | | |
| HealthTracker/Backup/FreshStartSheet.swift:92 | label | "Also remove from Apple Health" | | | |
| HealthTracker/Backup/FreshStartSheet.swift:109 | description | "A safety copy of your current data is saved first. Restore Previous Data brings it all back." | | | |
| HealthTracker/Backup/FreshStartSheet.swift:118 | description | "The weights and food HealthTracker wrote to Apple Health are removed from Health too. Restore Previous Data writes them back." | | | |
| HealthTracker/Backup/FreshStartSheet.swift:120 | description | "Nothing in Apple Health changes. What HealthTracker wrote there stays, and you can delete it in the Health app." | | | |
| HealthTracker/Backup/FreshStartSheet.swift:125 | description | "Fresh Start erases all of this on this device and on every device signed in to your iCloud account." | | | |
| HealthTracker/Backup/FreshStartSheet.swift:127 | description | "Fresh Start erases all of this on this device." | | | |
| HealthTracker/Backup/FreshStartSheet.swift:132 | description | "HealthTracker is empty. To get your data back, choose File > Restore Previous Data." | | | |
| HealthTracker/Backup/FreshStartSheet.swift:135 | description | "HealthTracker is empty, and what it wrote to Apple Health is removed at the next sync. To get it all back, use Restore Previous Data in Settings > Data." | | | |
| HealthTracker/Backup/FreshStartSheet.swift:137 | description | "HealthTracker is empty. To get your data back, use Restore Previous Data in Settings > Data." | | | |
| HealthTracker/Backup/FreshStartSheet.swift:146 | button | "Cancel" | | | |
| HealthTracker/Backup/FreshStartSheet.swift:150 | button | "Erase All Data" | | | |
| HealthTracker/Backup/FreshStartSheet.swift:157 | button | "Cancel" | | | |
| HealthTracker/Backup/FreshStartSheet.swift:162 | button | "Done" | | | |
| HealthTracker/Backup/FreshStartSheet.swift:176 | description | "HealthTracker couldn’t save a safety copy of your current data, so nothing was erased. Free up some storage, then try again." | | | |
| HealthTracker/Backup/FreshStartSheet.swift:178 | description | "Your data hasn’t changed. Try again." | | | |
| HealthTracker/Backup/OpenedFiles.swift:52 | other | "Inbox" | | | |
| HealthTracker/Backup/OpenedFiles.swift:101 | other | "Shopping List.htbackup" | | | |
| HealthTracker/Backup/OpenedFiles.swift:102 | other | "Eggs, milk, bread.\n" | | | |
| HealthTracker/Backup/RestoreSheet.swift:45 | description | "Restore from Backup" | | | |
| HealthTracker/Backup/RestoreSheet.swift:46 | description | "Restore Previous Data" | | | |
| HealthTracker/Backup/RestoreSheet.swift:61 | other | "Restoring…" | | | |
| HealthTracker/Backup/RestoreSheet.swift:66 | label | "Data Restored" | | | |
| HealthTracker/Backup/RestoreSheet.swift:90 | label | "File" | | | |
| HealthTracker/Backup/RestoreSheet.swift:95 | other | "Contents" | | | |
| HealthTracker/Backup/RestoreSheet.swift:97 | description | "Your data from before the last restore" | | | |
| HealthTracker/Backup/RestoreSheet.swift:98 | description | "Your data from before an earlier restore" | | | |
| HealthTracker/Backup/RestoreSheet.swift:101 | label | "Safety Copy" | | | |
| HealthTracker/Backup/RestoreSheet.swift:109 | label | "Saved" | | | |
| HealthTracker/Backup/RestoreSheet.swift:111 | label | "App Version" | | | |
| HealthTracker/Backup/RestoreSheet.swift:114 | description | "Safety Copy" / "Backup File" | | | |
| HealthTracker/Backup/RestoreSheet.swift:117 | header | "Records" | | | |
| HealthTracker/Backup/RestoreSheet.swift:118 | other | "Foods" | | | |
| HealthTracker/Backup/RestoreSheet.swift:119 | other | "Meals" | | | |
| HealthTracker/Backup/RestoreSheet.swift:120 | other | "Food Entries" | | | |
| HealthTracker/Backup/RestoreSheet.swift:121 | other | "Weights" | | | |
| HealthTracker/Backup/RestoreSheet.swift:122 | other | "Calorie Goals" | | | |
| HealthTracker/Backup/RestoreSheet.swift:123 | other | "Days of Active Energy" | | | |
| HealthTracker/Backup/RestoreSheet.swift:129 | description | "\(plan.healthWeights) weights from Apple Health aren’t restored. Apple Health keeps them, and HealthTracker reads them from there." | | | |
| HealthTracker/Backup/RestoreSheet.swift:133 | description | "\(plan.unreadable) records in this backup are damaged and will be skipped." | | | |
| HealthTracker/Backup/RestoreSheet.swift:152 | description | "A safety copy of your current data is saved first. To go back, use Restore Previous Data in Settings > Data." | | | |
| HealthTracker/Backup/RestoreSheet.swift:161 | description | "Restoring replaces all foods, meals, calorie goals and weights you entered in HealthTracker with the backup’s, on this device and on every device signed in to your iCloud account. Weights and Active Energy from Apple Health stay." | | | |
| HealthTracker/Backup/RestoreSheet.swift:163 | description | "Restoring replaces all foods, meals, calorie goals and weights you entered in HealthTracker on this device with the backup’s. Weights and Active Energy from Apple Health stay." | | | |
| HealthTracker/Backup/RestoreSheet.swift:167 | description | "Unknown" | | | |
| HealthTracker/Backup/RestoreSheet.swift:175 | button | "Cancel" | | | |
| HealthTracker/Backup/RestoreSheet.swift:179 | button | "Restore" | | | |
| HealthTracker/Backup/RestoreSheet.swift:186 | button | "Cancel" | | | |
| HealthTracker/Backup/RestoreSheet.swift:191 | button | "Done" | | | |
| HealthTracker/Backup/RestoreSheet.swift:208 | description | "HealthTracker now holds \(foods) foods, \(meals) meals and \(weights) weights from the backup. Apple Health catches up at the next sync." | | | |
| HealthTracker/Backup/RestoreSheet.swift:210 | description | "HealthTracker now holds \(foods) foods, \(meals) meals and \(weights) weights from the backup." | | | |
| HealthTracker/Backup/RestoreSheet.swift:220 | description | "Restore Didn’t Start" | | | |
| HealthTracker/Backup/RestoreSheet.swift:221 | description | "HealthTracker couldn’t save a safety copy of your current data, so nothing was changed. Free up some storage, then try again." | | | |
| HealthTracker/Backup/RestoreSheet.swift:225 | description | "Restore Failed" | | | |
| HealthTracker/Backup/RestoreSheet.swift:226 | description | "Your data hasn’t changed. Try again, or choose another backup." | | | |

## Reminders

| Location | Kind | Current text | Verdict | New text | Rule |
| --- | --- | --- | --- | --- | --- |
| HealthTracker/Reminders/ReminderScheduler.swift:130 | other | "UIApplicationSignificantTimeChangeNotification" | | | |

## Menus and App

| Location | Kind | Current text | Verdict | New text | Rule |
| --- | --- | --- | --- | --- | --- |
| HealthTracker/App/AppSection.swift:16 | description | "Today" | | | |
| HealthTracker/App/AppSection.swift:17 | description | "Log" | | | |
| HealthTracker/App/AppSection.swift:18 | description | "Foods" | | | |
| HealthTracker/App/AppSection.swift:19 | description | "Weight" | | | |
| HealthTracker/App/AppSection.swift:20 | description | "Trends" | | | |
| HealthTracker/App/HealthTrackerApp.swift:140 | other | "Food Data Sources" | | | |
| HealthTracker/App/NewItemCommands.swift:63 | other | "New Food from Barcode Photo…" | | | |
| HealthTracker/App/NewItemCommands.swift:65 | other | "Scan Barcode…" | | | |
| HealthTracker/App/NewItemCommands.swift:71 | button | "New Meal" | | | |
| HealthTracker/App/NewItemCommands.swift:74 | button | "New Food" | | | |
| HealthTracker/App/NewItemCommands.swift:76 | button | "New Food from Photos…" | | | |
| HealthTracker/App/NewItemCommands.swift:82 | button | "New Recipe" | | | |
| HealthTracker/App/NewItemCommands.swift:85 | button | "Import Recipe…" | | | |
| HealthTracker/App/NewItemCommands.swift:88 | button | "New Weight Entry" | | | |
| HealthTracker/App/NewItemCommands.swift:91 | button | "New Window" | | | |
| HealthTracker/App/RootView.swift:145 | label | "Hide Inspector" / "Show Inspector" | | | |
| HealthTracker/App/RootView.swift:147 | help | "Hide Inspector" / "Show Inspector" | | | |
| HealthTracker/App/RootView.swift:174 | button | "Settings" | | | |
| HealthTracker/Shared/Units.swift:13 | description | "Kilograms (kg)" | | | |
| HealthTracker/Shared/Units.swift:14 | description | "Pounds (lb)" | | | |
| HealthTracker/Shared/Units.swift:61 | description | "Calories (kcal)" | | | |
| HealthTracker/Shared/Units.swift:62 | description | "Kilojoules (kJ)" | | | |
| HealthTracker/Shared/Units.swift:84 | other | "\(value.formatted(.number.precision(.fractionLength(0)))) \(rawValue)" | | | |
| HealthTracker/Shared/Units.swift:125 | other | "\(amount.formatted(.number.precision(.fractionLength(0...1)))) \(unit.symbol)" | | | |

## Watch

| Location | Kind | Current text | Verdict | New text | Rule |
| --- | --- | --- | --- | --- | --- |
| HealthTrackerWatch/FoodLogList.swift:14 | label | "Log a food on your iPhone first" | | | |
| HealthTrackerWatch/FoodLogList.swift:25 | title | "Log" | | | |
| HealthTrackerWatch/FoodLogList.swift:41 | VoiceOver | "Favourite" | | | |
| HealthTrackerWatch/FoodLogList.swift:53 | VoiceOver | "Logs \(food.amountText) to the current meal" | | | |
| HealthTrackerWatch/HealthTrackerWatchApp.swift:37 | label | "Open HealthTracker on your iPhone" | | | |
| HealthTrackerWatch/HealthTrackerWatchApp.swift:50 | VoiceOver | "Sending" | | | |
| HealthTrackerWatch/HealthTrackerWatchApp.swift:52 | label | "Logged" | | | |
| HealthTrackerWatch/HealthTrackerWatchApp.swift:55 | description | "Sent, will log when your iPhone is nearby" | | | |
| HealthTrackerWatch/TodayGlance.swift:18 | title | "Today" | | | |
| HealthTrackerWatch/TodayGlance.swift:28 | other | "Eaten" | | | |
| HealthTrackerWatch/TodayGlance.swift:31 | other | "Goal" | | | |
| HealthTrackerWatch/TodayGlance.swift:33 | description | "Set a calorie goal on your iPhone to see what's left." | | | |
| HealthTrackerWatch/WeightLogView.swift:18 | title | "Weight" | | | |
| HealthTrackerWatch/WeightLogView.swift:60 | VoiceOver | "Weight" | | | |
| HealthTrackerWatch/WeightLogView.swift:70 | button | "Log" | | | |
| HealthTrackerWatch/WeightLogView.swift:75 | VoiceOver | "Logs \(text) now" | | | |

## Siri and Shortcuts

| Location | Kind | Current text | Verdict | New text | Rule |
| --- | --- | --- | --- | --- | --- |
| HealthTracker/Siri/HealthShortcuts.swift:11 | Siri | "Log food in \(.applicationName)" | | | |
| HealthTracker/Siri/HealthShortcuts.swift:12 | Siri | "Log a meal in \(.applicationName)" | | | |
| HealthTracker/Siri/HealthShortcuts.swift:13 | Siri | "Add food to \(.applicationName)" | | | |
| HealthTracker/Siri/HealthShortcuts.swift:15 | Siri | "Log Food" | | | |
| HealthTracker/Siri/HealthShortcuts.swift:21 | Siri | "Log my weight in \(.applicationName)" | | | |
| HealthTracker/Siri/HealthShortcuts.swift:22 | Siri | "Record my weight in \(.applicationName)" | | | |
| HealthTracker/Siri/HealthShortcuts.swift:24 | Siri | "Log Weight" | | | |
| HealthTracker/Siri/HealthShortcuts.swift:30 | Siri | "How many calories do I have left in \(.applicationName)" | | | |
| HealthTracker/Siri/HealthShortcuts.swift:31 | Siri | "Calories left in \(.applicationName)" | | | |
| HealthTracker/Siri/HealthShortcuts.swift:33 | Siri | "Calories Left" | | | |
| HealthTracker/Siri/HealthShortcuts.swift:39 | Siri | "What did I eat in \(.applicationName)" | | | |
| HealthTracker/Siri/HealthShortcuts.swift:40 | Siri | "What have I logged in \(.applicationName)" | | | |
| HealthTracker/Siri/HealthShortcuts.swift:42 | Siri | "What I Ate" | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:46 | Siri | "on \(formattedDate)" | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:51 | Siri | "the past week" | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:52 | Siri | "the past 30 days" | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:53 | Siri | "the past 6 months" | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:54 | Siri | "the past year" | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:64 | Siri | "Set a calorie goal in Settings to see what's left." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:74 | Siri | "\(today ? "You're" : "You were") \(amount) over your goal." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:75 | Siri | "\(today ? "You have" : "You had") \(amount) left." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:79 | Siri | "\(today ? "You're" : "You were") \(amount) over your goal \(dayPhrase)." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:80 | Siri | "\(today ? "You have" : "You had") \(amount) left \(dayPhrase)." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:91 | Siri | "the foods \(dayPhrase)" / "\(dayPhrase)'s foods" | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:92 | Siri | "None of \(foods) list \(name)." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:97 | Siri | "You've had" / "You had" | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:98 | Siri | "\(had) \(value) of \(name) \(dayPhrase)." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:99 | Siri | "\(had) at least \(value) of \(name) \(dayPhrase). Some foods don't list it." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:125 | Siri | "a snack" | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:128 | Siri | "You didn't log \(what) \(dayPhrase)." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:132 | Siri | ", and " | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:133 | Siri | "\(capitalized(dayPhrase)) you had \(joined)." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:140 | Siri | "You haven't logged a weight yet." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:141 | Siri | "Your latest weight is \(weight(kilograms, units: units)), from \(datePhrase)." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:148 | Siri | "There aren't enough weigh-ins in \(over) to show a trend." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:150 | Siri | "Your weight trend is steady over \(over)." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:151 | Siri | "Your weight trend is \(rounded < 0 ? "down" : "up") \(weight(abs(kilograms), units: units)) over \(over)." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:161 | Siri | "You haven't logged enough over \(over) to show an average." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:163 | Siri | "Over \(over) you averaged \(energy(average, units: units)) a day" | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:166 | Siri | ", and stayed within your budget on \(summary.daysOnBudget) of \(summary.daysWithBudget) \(days)." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:188 | Siri | "as a snack" / "for \(mealType.name.lowercased())" | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:189 | Siri | "Logged \(list(items)) \(meal) \(dayPhrase)." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:192 | Siri | "You're \(energy(abs(left), units: units)) over your goal." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:193 | Siri | "You have \(energy(left, units: units)) left." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:199 | Siri | "Logged \(weight(kilograms, units: units))." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:204 | Siri | "Changed \(name) to \(self.amount(amount, units: units))." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:210 | Siri | "Changed \(name) to \(self.amount(amount, units: units)) and moved it to \(mealPhrase(mealType))." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:215 | Siri | "Moved \(name) to \(mealPhrase(mealType))." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:219 | Siri | "a snack" | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:224 | Siri | "Add \(name) in New Food, then log it." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:229 | Siri | "Changed your weight to \(weight(kilograms, units: units))." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:235 | Siri | "Delete \(name) from \(mealType == .snack ? "your snack" : mealType.name.lowercased()) \(dayPhrase)?" | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:240 | Siri | "Delete your weight of \(weight(kilograms, units: units)) from \(dayPhrase)?" | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:245 | Siri | "Deleted \(name)." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:251 | Siri | "I couldn't find \(name) in your foods, so I didn't log anything. Do you want to add it?" | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:258 | Siri | "100 g" / "250 ml" | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:259 | Siri | "How much \(name)?" | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:261 | Siri | "How much \(name)? For example \(joined)." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:266 | Siri | "That amount doesn't fit \(name)'s label, so I didn't change anything." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:271 | Siri | "That weight is from \(sourceName ?? "Apple Health"). Change or delete it in the Health app." | | | |
| Packages/HealthCore/Sources/HealthCore/Siri/SiriAnswers.swift:307 | Siri | "You haven't logged anything today." / "You didn't log anything \(dayPhrase)." | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:11 | Siri | "Meal" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:13 | Siri | "Breakfast" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:14 | Siri | "Lunch" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:15 | Siri | "Dinner" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:16 | Siri | "Snack" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:60 | Siri | "Nutrient" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:62 | Siri | "Calories" / "Energy" / "Kilojoules" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:63 | Siri | "Fat" / "Total fat" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:64 | Siri | "Saturated Fat" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:65 | Siri | "Trans Fat" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:66 | Siri | "Polyunsaturated Fat" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:67 | Siri | "Monounsaturated Fat" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:68 | Siri | "Cholesterol" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:69 | Siri | "Sodium" / "Salt" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:70 | Siri | "Potassium" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:71 | Siri | "Carbohydrate" / "Carbs" / "Carbohydrates" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:72 | Siri | "Fibre" / "Fiber" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:73 | Siri | "Sugars" / "Sugar" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:74 | Siri | "Added Sugars" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:75 | Siri | "Protein" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:76 | Siri | "Vitamin A" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:77 | Siri | "Vitamin C" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:78 | Siri | "Vitamin D" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:79 | Siri | "Calcium" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:80 | Siri | "Iron" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:94 | Siri | "Trend" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:96 | Siri | "Weight" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:97 | Siri | "Calories" / "Energy" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:108 | Siri | "Range" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:110 | Siri | "Week" / "Past week" / "7 days" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:111 | Siri | "Month" / "Past month" / "30 days" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:112 | Siri | "6 Months" / "Six months" / "Half a year" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AppEnums.swift:113 | Siri | "Year" / "Past year" / "12 months" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AskIntents.swift:13 | Siri | "Calories Left" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AskIntents.swift:14 | Siri | "Tells you how many calories are left of your goal." | | | |
| Packages/HealthIntents/Sources/HealthIntents/AskIntents.swift:18 | Siri | "Day" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AskIntents.swift:35 | Siri | "Nutrient Total" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AskIntents.swift:36 | Siri | "Tells you a day's total of a nutrient." | | | |
| Packages/HealthIntents/Sources/HealthIntents/AskIntents.swift:40 | Siri | "Nutrient" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AskIntents.swift:43 | Siri | "Day" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AskIntents.swift:51 | Siri | "Total \(\.$nutrient)" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AskIntents.swift:66 | Siri | "What I Ate" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AskIntents.swift:67 | Siri | "Tells you what you logged on a day, or for one meal." | | | |
| Packages/HealthIntents/Sources/HealthIntents/AskIntents.swift:71 | Siri | "Day" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AskIntents.swift:74 | Siri | "Meal" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AskIntents.swift:82 | Siri | "What I ate" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AskIntents.swift:99 | Siri | "Trend" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AskIntents.swift:100 | Siri | "Tells you your weight trend or average calories over a range, or your latest weight." | | | |
| Packages/HealthIntents/Sources/HealthIntents/AskIntents.swift:104 | Siri | "Trend" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AskIntents.swift:108 | Siri | "Range" | | | |
| Packages/HealthIntents/Sources/HealthIntents/AskIntents.swift:116 | Siri | "\(\.$kind) trend" | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:10 | Siri | "Change Logged Food" | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:11 | Siri | "Changes the amount, meal or time of a logged food." | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:15 | Siri | "Logged Food" | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:18 | Siri | "Amount" / "Such as “two servings” or “150 grams”." | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:21 | Siri | "Meal" | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:24 | Siri | "Time" | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:32 | Siri | "Change \(\.$entry)" | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:57 | Siri | "Delete Logged Food" | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:58 | Siri | "Deletes a logged food, after asking." | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:62 | Siri | "Logged Food" | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:70 | Siri | "Delete \(\.$entry)" | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:81 | Siri | "Delete" / "Cancel" | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:91 | Siri | "Change Weight" | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:92 | Siri | "Changes a weight you recorded in HealthTracker." | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:96 | Siri | "Weight Entry" | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:99 | Siri | "New Weight" | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:102 | Siri | "Date" | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:110 | Siri | "Change \(\.$entry)" | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:135 | Siri | "Delete Weight" | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:136 | Siri | "Deletes a weight you recorded in HealthTracker, after asking." | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:140 | Siri | "Weight Entry" | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:148 | Siri | "Delete \(\.$entry)" | | | |
| Packages/HealthIntents/Sources/HealthIntents/EditIntents.swift:160 | Siri | "Delete" / "Cancel" | | | |
| Packages/HealthIntents/Sources/HealthIntents/FoodEntity.swift:11 | Siri | "Food" / "\(placeholder: .int) foods" | | | |
| Packages/HealthIntents/Sources/HealthIntents/FoodEntity.swift:16 | Siri | "Name" | | | |
| Packages/HealthIntents/Sources/HealthIntents/FoodEntity.swift:19 | Siri | "Brand" | | | |
| Packages/HealthIntents/Sources/HealthIntents/FoodEntity.swift:22 | Siri | "Servings" | | | |
| Packages/HealthIntents/Sources/HealthIntents/FoodEntity.swift:25 | Siri | "Favourite" | | | |
| Packages/HealthIntents/Sources/HealthIntents/FoodEntryEntity.swift:12 | Siri | "Logged Food" / "\(placeholder: .int) logged foods" | | | |
| Packages/HealthIntents/Sources/HealthIntents/FoodEntryEntity.swift:17 | Siri | "Food" | | | |
| Packages/HealthIntents/Sources/HealthIntents/FoodEntryEntity.swift:20 | Siri | "Amount" | | | |
| Packages/HealthIntents/Sources/HealthIntents/FoodEntryEntity.swift:23 | Siri | "Meal" | | | |
| Packages/HealthIntents/Sources/HealthIntents/FoodEntryEntity.swift:26 | Siri | "Time" | | | |
| Packages/HealthIntents/Sources/HealthIntents/FoodEntryEntity.swift:29 | Siri | "Energy" | | | |
| Packages/HealthIntents/Sources/HealthIntents/LogIntents.swift:15 | Siri | "Log Food" | | | |
| Packages/HealthIntents/Sources/HealthIntents/LogIntents.swift:16 | Siri | "Logs foods from your library to a meal." | | | |
| Packages/HealthIntents/Sources/HealthIntents/LogIntents.swift:23 | Siri | "Foods" / "Each food with its amount, such as “two eggs”." | | | |
| Packages/HealthIntents/Sources/HealthIntents/LogIntents.swift:26 | Siri | "Meal" | | | |
| Packages/HealthIntents/Sources/HealthIntents/LogIntents.swift:29 | Siri | "Day" | | | |
| Packages/HealthIntents/Sources/HealthIntents/LogIntents.swift:33 | Siri | "Food" | | | |
| Packages/HealthIntents/Sources/HealthIntents/LogIntents.swift:37 | Siri | "Amount" | | | |
| Packages/HealthIntents/Sources/HealthIntents/LogIntents.swift:45 | Siri | "Log \(\.$items)" | | | |
| Packages/HealthIntents/Sources/HealthIntents/LogIntents.swift:64 | Siri | "Which one did you mean for “\(item)”?" | | | |
| Packages/HealthIntents/Sources/HealthIntents/LogIntents.swift:114 | Siri | "Log Weight" | | | |
| Packages/HealthIntents/Sources/HealthIntents/LogIntents.swift:115 | Siri | "Records your body weight." | | | |
| Packages/HealthIntents/Sources/HealthIntents/LogIntents.swift:119 | Siri | "Weight" | | | |
| Packages/HealthIntents/Sources/HealthIntents/LogIntents.swift:122 | Siri | "Date" | | | |
| Packages/HealthIntents/Sources/HealthIntents/LogIntents.swift:130 | Siri | "Log weight \(\.$weight)" | | | |
| Packages/HealthIntents/Sources/HealthIntents/LogIntents.swift:138 | Siri | "That weight doesn't look right, so I didn't log it." | | | |
| Packages/HealthIntents/Sources/HealthIntents/SiriActions.swift:21 | Siri | "I couldn't find that anymore. It may have been deleted." | | | |
| Packages/HealthIntents/Sources/HealthIntents/SiriActions.swift:22 | Siri | "Tell me which foods to log, such as “two eggs and a slice of toast”." | | | |
| Packages/HealthIntents/Sources/HealthIntents/SiriActions.swift:240 | Siri | "your weight of \(SiriAnswers.weight(weight.kilograms, units: units))" | | | |
| Packages/HealthIntents/Sources/HealthIntents/WeightEntryEntity.swift:11 | Siri | "Weight" / "\(placeholder: .int) weights" | | | |
| Packages/HealthIntents/Sources/HealthIntents/WeightEntryEntity.swift:16 | Siri | "Date" | | | |
| Packages/HealthIntents/Sources/HealthIntents/WeightEntryEntity.swift:19 | Siri | "Weight" | | | |
| Packages/HealthIntents/Sources/HealthIntents/WeightEntryEntity.swift:22 | Siri | "From Apple Health" | | | |

## HealthCore display text

| Location | Kind | Current text | Verdict | New text | Rule |
| --- | --- | --- | --- | --- | --- |
| Packages/HealthCore/Sources/HealthCore/LabelScanning/LabelChecks.swift:69 | other | "\(Int(stated.rounded())) kcal doesn't match the \(Int(computed.rounded())) kcal its carbohydrate, protein and fat suggest." | | | |
| Packages/HealthCore/Sources/HealthCore/LabelScanning/LabelChecks.swift:71 | other | "More than \(parent.name), which includes it." | | | |
| Packages/HealthCore/Sources/HealthCore/LabelScanning/LabelChecks.swift:73 | other | "Too high for a food: check the amount and unit." | | | |
| Packages/HealthCore/Sources/HealthCore/LabelScanning/LabelChecks.swift:75 | other | "No serving weight or volume was found, so this food can only be logged in servings." | | | |
| Packages/HealthCore/Sources/HealthCore/LabelScanning/LabelChecks.swift:77 | other | "Not found on the label." | | | |
| Packages/HealthCore/Sources/HealthCore/LabelScanning/LabelChecks.swift:79 | other | "\"\(name)\" wasn't recognised as a nutrient and was left out." | | | |
| Packages/HealthCore/Sources/HealthCore/LabelScanning/LabelChecks.swift:81 | other | "The scan wasn't sure about this value." | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:54 | other | "Energy" | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:55 | other | "Fat" | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:56 | other | "Saturated Fat" | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:57 | other | "Trans Fat" | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:58 | other | "Polyunsaturated Fat" | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:59 | other | "Monounsaturated Fat" | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:60 | other | "Cholesterol" | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:61 | other | "Sodium" | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:62 | other | "Potassium" | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:63 | other | "Carbohydrate" | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:64 | other | "Fibre" | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:65 | other | "Sugars" | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:66 | other | "Added Sugars" | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:67 | other | "Protein" | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:68 | other | "Vitamin A" | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:69 | other | "Vitamin C" | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:70 | other | "Vitamin D" | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:71 | other | "Calcium" | | | |
| Packages/HealthCore/Sources/HealthCore/Nutrition/Nutrient.swift:72 | other | "Iron" | | | |
| Packages/HealthCore/Sources/HealthCore/Reminders/Reminders.swift:38 | other | "Breakfast" | | | |
| Packages/HealthCore/Sources/HealthCore/Reminders/Reminders.swift:39 | other | "Lunch" | | | |
| Packages/HealthCore/Sources/HealthCore/Reminders/Reminders.swift:40 | other | "Dinner" | | | |
| Packages/HealthCore/Sources/HealthCore/Reminders/Reminders.swift:41 | other | "Weight" | | | |
| Packages/HealthCore/Sources/HealthCore/Reminders/Reminders.swift:210 | other | "Log \(subject(of: reminder))" | | | |
| Packages/HealthCore/Sources/HealthCore/Reminders/Reminders.swift:214 | other | "You haven't logged \(subject(of: reminder)) today." | | | |
| Packages/HealthCore/Sources/HealthCore/Reminders/Reminders.swift:222 | other | "your weight" | | | |
| Packages/HealthCore/Sources/HealthCore/Watch/WatchLogRequest.swift:66 | other | "This food was deleted on your iPhone." | | | |
| Packages/HealthCore/Sources/HealthCore/Watch/WatchLogRequest.swift:67 | other | "This amount no longer fits the food. Log it on your iPhone." | | | |
| Packages/HealthCore/Sources/HealthCore/Watch/WatchLogRequest.swift:68 | other | "That weight is out of range." | | | |
| Packages/HealthCore/Sources/HealthCore/Watch/WatchLogRequest.swift:69 | other | "Update HealthTracker on your iPhone and watch." | | | |
| Packages/HealthCore/Sources/HealthCore/Watch/WatchLogRequest.swift:70 | other | "Couldn't log this. Try again on your iPhone." | | | |
| Packages/HealthCore/Sources/HealthCore/Watch/WatchWeightPicker.swift:87 | other | "Over" / "Left" | | | |

## Permissions

| Location | Kind | Current text | Verdict | New text | Rule |
| --- | --- | --- | --- | --- | --- |
| HealthTracker/Info.plist:51 | permission | "NSHealthShareUsageDescription: HealthTracker reads your active energy to work out your remaining calories, and your weight to keep it in sync with Apple Health." | | | |
| HealthTracker/Info.plist:53 | permission | "NSHealthUpdateUsageDescription: HealthTracker saves the weights and food you log to Apple Health." | | | |
| project.yml:67 | permission | "INFOPLIST_KEY_NSCameraUsageDescription: HealthTracker uses the camera to photograph food packaging, so it can read the nutrition label." | | | |
