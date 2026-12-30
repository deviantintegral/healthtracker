# UI text rules

Rules and a glossary for everything a person reads or hears from the app: SwiftUI text, menu commands, tooltips, VoiceOver labels, alerts, permission prompts, and Siri and Shortcuts text (including `SiriAnswers` and `LabelChecks` in HealthCore). Canadian English throughout. Examples are quoted from the app; a "Bad" example may be a string the review changes, or a plausible variant.

## Rules

1. **Say what it does.** Buttons and menu items are a verb and an object. Never "Submit" or "Yes", and "OK" only to acknowledge an alert that only informs (as Apple's guidelines allow).
   Good: "Delete Meal", "Scan Food". Bad: "OK" or "Yes" as the button that confirms an action.
2. **Case.** Title case for titles, buttons, menu items, section headers, and picker and toggle labels. Sentence case, with a full stop, for descriptions, footers and alert messages.
   Good: "Log Meal Again Today"; "Star a food to keep it here and at the top of Add Food." Bad: "Log meal again today".
3. **Ellipsis.** One "…" character, only when the command opens something that needs more input before it acts. Never "...".
   Good: "Delete Meal…" (asks first), "Edit Meal…". Bad: "Delete Meal..." or "Edit Meal" for a command that opens a form.
4. **One name per concept.** Use the glossary's term everywhere, Siri included.
   Good: "Add to My Foods". Bad: calling the same foods "common foods" in one screen and "Reference Foods" in another.
5. **Canadian English.** "Favourites", "millilitres", "colour".
   Good: "Add to Favourites". Bad: "Add to Favorites".
6. **Plain words.** No internal terms (store, snapshot, sync coordinator, catalogue, model, payload), no raw enum or error text.
   Good: "Couldn’t read the barcode. Try a clearer photo." Bad: "Catalogue lookup failed".
7. **Short.** A description is one or two sentences: what happens, then what to do. Detail most people don't need goes, or moves to a footer.
   Good: "Enter values exactly as the label states them." Bad: a Settings footer that explains how Health permissions work in four sentences.
8. **Next step.** Empty, error and permission-denied states say what's wrong and what to do about it, without blame.
   Good: "Sync with Apple Health couldn’t be turned off, so nothing was changed. Try again." Bad: "Error".
9. **Destructive actions name what's lost.** A confirmation's button repeats the action.
   Good: "Delete this meal and its foods?" with "Delete Meal". Bad: "Are you sure?" with "Yes".
10. **Device-neutral in shared code.** "Choose" or "select" rather than "tap" or "click". Platform words only in `#if os(...)` branches.
    Good: "Choose from Photos…". Bad: "tap your profile" outside an iOS branch.
11. **Numbers and units come from formatters** and the user's unit settings, not typed into prose.
    Sentences say "calories" (`energyUnit.formatInSentence(kilocalories:)`: "1,730 calories"); figures, rows, fields and charts keep "kcal" (`energyUnit.format(kilocalories:)`). With kJ chosen, both say "kJ".
    Good: `energyUnit.format(kilocalories:)` ("110 kcal" or kJ) on a food row. Bad: "Calories (kcal)" typed into a label that shows kJ.
12. **VoiceOver.** Every icon-only control has a label. Labels don't repeat the role ("button") or the visible text.
    Good: "Remove photo 2". Bad: "Remove photo button".
13. **Siri reads it aloud.** Spoken text has no symbols or abbreviations a voice would stumble on, and reads as a sentence.
    Good: "You have 450 calories left." Bad: "450 kcal remaining · 3 meals".
14. **Localisable.** Whole sentences through `String(localized:)` or `LocalizedStringKey`, with interpolation. Never fragments joined together.
    Good: `String(localized: "HealthTracker now holds \(foods) foods, \(meals) meals and \(weights) weights from the backup.")`. Bad: `String(localized: "All foods…") + " " + wayBack`.
15. **Curly apostrophes and quotation marks.** Shown and spoken text uses ’ and “ ”, never ' or ".
    Good: "Can’t Import Recipe". Bad: "Can't Import Recipe".
    `.github/scripts/check-ui-apostrophes.sh` (CI's Linux job) fails on a straight apostrophe in the apps' and packages' sources. Text that isn't shown to people and must match other text exactly (model prompts, spoken-name data, patterns) stays straight and is listed, with its reason, in `.github/scripts/ui-apostrophe-allowlist.txt`. The check covers apostrophes only: a straight double quote is also Swift's string syntax, so quotation marks are checked in review.

## Glossary

| Term | Use for | Don't use |
| --- | --- | --- |
| Calories | The day's budget and totals: Today's and Trends' "Calories", "Calories Left" (Siri), "Calories Remaining". | "Energy" for a budget or total. |
| Energy | The nutrient row on a food or amount, and the unit picker, where the unit may be kJ. | "Calories" on a row that can show kJ. |
| Active Energy | Apple Health's name for burned energy. It never changes. | "Calories Burned", "Activity". |
| Delete | Removing data: a meal, a logged food, a food, a weight. A logged food's editor says "Delete from Log", since the food itself stays in My Foods. | "Remove" for data that is gone afterwards. |
| Remove | Taking something out of a list or slot without deleting it: an ingredient, a photo, a favourite ("Remove from Favourites"). | "Delete" for these. |
| Reference Foods | The bundled foods from published sources, in the Foods section and its title. In empty states: "Reference Foods, such as apples or flour". | "Common foods", "built-in foods", "database foods". |
| My Foods | The user's own foods. "Add to My Foods" copies a Reference Food into them. | "Library", "Saved Foods". |
| Serving, Package | Unit picker labels on the amount screen, with the size's weight or volume: "Serving (30 g)", "Package (500 g)". Other sizes show their own name, with the weight when the name doesn't give it: "1 cup (244 g)". A size with no weight or volume is named for the amount typed: "slice" for one of "1 slice", "slices" for two. The food form's Package toggle marks the package. | "Portion", "Pack", "Container". |
| Logged amounts | An amount of a named size, in lists and from Siri, from HealthCore's `PortionText`: the number multiplied out, the name made plural, then the weight or volume ("1 slice · 35 g", "2 slices · 70 g", "1½ cups · 350 g"; Siri says a comma for the dot). Plurals are English only, like the names; a name the rule can't count keeps "2 × name". Source names are tidied only where shown ("amount to make 250ml" reads "Makes 250 ml"). A Reference Food row reads "95 kcal per 1 medium fruit (182 g)" when its source has a single-item portion, else "52 kcal per 100 g". | "2 × 1 slice (35 g)" for a size that can be counted; plurals typed into a string. |
| Log (verb) | Recording that you ate a food or weighed in: "Log Again Today", "Log a Meal", "Log…" for a food in Foods (it asks for an amount and a meal), and the amount screen's confirm button in Add Food and Log… ("Save" when editing an amount). | "Add" for this. |
| Add | Putting something into a list or form: "Add Ingredient", "Add to Favourites", "Add Serving Size". "Add Food" stays as the name of the logging dialog. | "Log" for these. |
| Quick Calories | The calories-only entry and its form: the Add Food button, the Apple Watch's Log page button and its number pad's title, "Log Quick Calories…" in menus (a form follows, so the ellipsis), the form's "Log" and, when editing, "Save". Its energy field is "Energy", since it may show kJ. | "Quick Add", "Calories Only", "Log Calories". |
| Logged food | A food in a meal in the Log, in prose and counts ("Logged Foods"). | "Food Entry", "Item". |
| Search All Foods | The prompt of a search that covers My Foods and Reference Foods (Add Food, Foods). Its results show My Foods, then Restaurant Foods, then Reference Foods. | "Search Foods" for such a search: it reads as filtering only the short list on screen. |
| Done | The button that closes a dialog after something was saved in it (Add Food after a log), or the recipe ingredient picker, which stays open to add several foods. It replaces Cancel, which would suggest the log is thrown away. | "Close", or "Cancel" after a save. |
| Logged, Deleted | Undo banners name what changed in the past tense, then offer Undo: "Logged Oats" (from Foods, with the meal: "Logged Oats to Lunch"), "Deleted Banana", "Deleted 2 Foods", "Deleted Breakfast", "Deleted Weight", "Dismissed Scan", "Merged 2 Foods into Oikos Yogurt", "Cleared Weight Goal", "Updated Peanut Butter" (Apply Scanned Label). | "Added", "Removed", "Success". |
| Discard Changes, Keep Editing | The two answers when Cancel would lose unsaved changes. The question names what's lost: "Discard this new food?", "Discard your changes to this recipe?", "Discard this scan?" (with "The label reading and photos will be lost."). | "Don't Save", "Delete", "OK". |
| More Nutrients | The food form’s collapsed nutrients: the ones most labels don’t print, under the always-shown ones. | "Other Nutrients", "Advanced", "Details". |
| Show Food | New Food’s button under "You already have Plain Greek Yogurt (Oikos).": closes the form without saving and shows that food's details in Foods. | "Use Existing" (a scan’s button, which drops the scan), "Open". |
| Food | Any food or recipe the user can log. | "Item", "Product" (except a scanned "product" barcode, where the label says so). |
| Weight | A weight the user records, as in "Log Weight": the Weight toolbar and empty-state buttons and the form's title for a new weight are "Log Weight", the File menu command is "Log Weight…", and the form for an existing weight is "Edit Weight". The Siri phrase "Record my weight" stays (invocation phrases never change). | "Body Weight", except where it must be told apart from food weight (the Units picker). |
| Goal Weight | The weight the user is aiming for, as on the Weight screen and Trends. Progress is one line from `WeightGoalText`, naming the Trend Weight it is measured from: "Trend 79.6 kg · 2.4 kg to go · by Mar 12" (target date), "Trend 79.6 kg · 2.4 kg to go · Projected Mar 12", or "Goal Reached · Trend 75.2 kg". The Weight header shows the trend as its own figure, so its line leaves it out ("2.4 kg to go · by Mar 12"), with the change under it ("Down 2.4 kg from 82.0 kg"). The Trends weight chart labels its line "Goal Weight", and names a goal off the chart at that edge ("Goal Weight 75.0 kg" with an arrow; VoiceOver: "Goal Weight 75.0 kg, below the chart"). | "Target Weight", "Ideal Weight". |
| My Goals | The Settings pane with Daily Calorie Goal, Weight Goal (and its result), Profile and Goal History, in that order. Set a Goal and Today's Daily Goal row open it. | "Goals", "Targets". |
| Daily Calorie Goal | My Goals' section header for the calorie goal. Its field is the Daily Goal, which is also the name of the calorie goal's dashed line on Trends (legend, a chosen day's values, the inspector). | "Calorie Goal" as the header; a bare "Goal" on Trends. |
| Budget | The Daily Goal plus that day's Active Energy, on Trends: the green line, the headline's second number ("Daily average eaten of budget"), "On budget". Explained once in the card's footnote: "Budget is your Daily Goal plus Active Energy." | "Allowance", "Target". |
| Trend Weight | The smoothed weight progress is measured from: the Weight header's "Trend Weight", "Trend 79.6 kg" in progress lines (spoken "trend weight 79.6 kilograms"), "your trend weight of 79.6 kg" in My Goals. | "Average Weight", "Smoothed Weight". |
| Weight Goal | The feature and its My Goals section. The goal itself is the Goal Weight. | "Target", "Weight Target". |
| Target Date | The optional date the user wants to reach the Goal Weight by. Progress shows it as "by Mar 12". Its row reads "Target Date" with "Add" (VoiceOver: "Add Target Date"), then the date once picked; the picker saves on "Done" and has "Remove Target Date". When a later date would clear a recommendation's warnings, the result offers "Change Target Date to May 30" with "By May 30 this would be 1,450 calories a day." When the date would need a daily goal of zero or less, the result gives no number: "You can’t reach 70.0 kg by Jan 16, 2027 by eating less. Choose a later target date.", with the same offer. With no later date to offer: "You can’t reach 70.0 kg by Jan 16, 2027 with a daily goal above zero." | "Deadline", "End Date", a bare "Date" row. |
| Projected Date | When the current Daily Goal would reach the Goal Weight, when there is no Target Date: "Projected Mar 12", "around Mar 12" in Settings. When it never does: "No projected date", "Over 2 years away". | "Estimated Date", "ETA". |
| Maintenance | The daily energy that keeps weight steady, in My Goals' weight goal footnote ("Your maintenance is currently estimated to be about 2,090 calories a day, from your last 28 days." or "…from your profile."). | "TDEE", "Baseline", "Maintenance calories" as a label. |
| Use This Goal | The button that saves the recommended daily goal. A goal saved with it reads "From your weight goal" under Today's Daily Goal and under its date in Goal History (VoiceOver: "1,820 kcal, from your weight goal"); a goal typed into the Daily Goal field has no such line. | "Apply", "Set Goal" for this button (Set Goal is the undo name). |
| Goal Reached | The progress line once the Goal Weight is reached (spoken: "Goal reached"). | "Goal Achieved", "Done". |
| Profile | My Goals' section for birth date, sex and height, used to estimate Maintenance, and the welcome page that asks for them with Current Weight. Its "Birth Date" row works like Target Date: "Add", then the date; the picker saves on "Done" and has "Remove Birth Date". | "Body Profile", "About You", a bare "Date" row. |
| Current Weight | The welcome's weight field on Profile, prefilled with the latest weigh-in and its source: "From Apple Health, Dec 15" or "Logged Dec 15". A changed value is logged (undo name "Log Weight"). | "Starting Weight", "Today's Weight". |
| Fill from Apple Health | The Profile button that reads birth date, sex and height from Apple Health (iPhone and iPad). | "Import", "Sync from Health". |
| Goal warnings | Never blocking. One row per goal, with an information symbol, each warning a sentence that says why. Floor: "Below 1,200 calories a day is lower than usually advised without medical support." (1,500 for male). Pace: "This would lose about 1.1 kg a week, more than 1% of your weight." (or "gain"). Then what helps, on the recommendation only and only when a later Target Date clears it: "A later target date raises it.", "A later target date slows it." or "A later target date raises it and slows the pace." | "Unsafe", "Dangerous", "You must", a warning triangle. |
| Backup & Restore | The Settings pane (a tab on the Mac) for exporting, restoring and Fresh Start. | "Data", "Data Management". |
| iCloud Sync | The first section of Backup & Restore. Its Status is "Last sync completed", "Syncing…", "Waiting for first sync", "Waiting for iCloud", "Offline", "Not signed in to iCloud", "iCloud not available", "iCloud needs attention", "Sync problem" or "Off", with a line under it saying what it means or what to do (HealthCore's `ICloudSyncText`). Rows "Last Upload" and "Last Download" ("Never" before the first). It speaks of this device only, and never says that all data has arrived: a first sync comes in parts. | "Up to date", "Synced" or "All devices", which claim what the app can't know; "Error", "Export", "Import", "CloudKit". |
| Calories (widget) | The iPhone, iPad and Mac widget's name. Its figures are worded as on the watch face: "820 kcal left", "120 over". "As of 10:12" is when they were last updated. | "Updated", "Last sync". |
| Waiting for Today’s Calories | The widget after midnight, until the app runs, with "Open HealthTracker to update". With no figures yet it is titled "Calories" and reads "Open HealthTracker to see today’s calories". As on the watch’s Today. | "No data", "Outdated", yesterday’s figures. |
| Copy Details | Copies the technical errors behind a sync problem. It reads "Details Copied" for a moment. | "Copy Error", "Copy Log". |
| Apple Health | The service, in labels and footers. "Health app" only where it names the iOS app to open. | A bare "Health" for the service. |
| Tips | The screen tips and their switch: "Tips", "Show Tips" (the toggle on the welcome's last page and Settings > About's switch), "Show Welcome and Tips Again" (Settings > About and Help). | "Tour", "intro", "onboarding", "hints" in the UI. |
| Welcome | The sheet shown the first time the app opens, and its optional steps: Apple Health, Units, Profile, Weight Goal. Each step shows "Step 2 of 3"; "Skip Setup" leaves at any point. The last page's note reads "Optional. You can change these later in Settings > My Goals.", and its button reads "Skip" until something is entered, then "Done". When a number typed on Profile or Weight Goal isn’t saved yet, "Skip Setup" and "Skip" ask first: "Are you sure you want to skip setup?" with "Any changes to your goals will be lost." (on Profile, "…to your profile…"), answered with "Skip" or "Cancel". With iCloud sync, a first launch shows "Syncing with iCloud…" with "Set Up Now", and under it "This can take a minute.", after a minute "The first sync on a new device can take a while." instead, or, with no network, "You’re offline. Syncing continues when you’re back online." If data arrives once setup has begun, "Use Your Data from iCloud?" is answered with "Use iCloud Data" or "Continue Setup". Once the data is in, iPhone and iPad show the "Apple Health" page alone, with no step count or "Skip Setup". | "Tour", "intro", "onboarding", "setup wizard". |
| What’s New | The release notes: the sheet after an update (closed with "Continue"), Settings > About’s row, and Help > "What’s New in HealthTracker". Each release is "Version 0.3.0", with its changes under "New", "Improved" and "Fixed". | "Release Notes" or "Changelog" as a title, "Updates". |
| Scan Food | The feature and its sheet, starting with the barcode: "Scan Food" in Foods and Add Food, File > Scan Food…. Its barcode step is titled "Scan Food", the photo step "Scan Label". Edit Food’s "Add Barcode…" opens the same barcode step titled "Add Barcode". | "Scan Product", "Scan Label" for the feature or its first step. |
| Product Found | The title of the step after a barcode matches bundled data: Name and Brand fields, the barcode with Edit Barcode…, "Already in Your Foods?" with Use Existing, then the nutrition per "Per <serving name>", "Per 100 g" or "Per 100 ml", with Serving and Package rows, then the optional "Front" and "Nutrition Panel" photos. | "Found" as a title, "Product Info", "Result". |
| No Barcode | The barcode step’s button for a product with no barcode or one that won’t read. It goes on to the photos. | "Skip" for this button (Skip stays on Welcome steps and for skipping a photo). |
| Enter Barcode…, Edit Barcode… | Type a barcode that won’t scan, or correct a misread one. The sheet’s titles are "Enter Barcode" and "Edit Barcode", and its button "Use Barcode". | "Type Barcode", "Change Barcode", "Manual Entry", "Look Up" for the button. |
| Listed In | Edit Food’s row under a barcode the bundled data has, naming the source and its licence: "Open Food Facts (Open Database License (ODbL) 1.0)". It credits the source without saying the food’s values came from it, because they may have been typed. | "Source" for this row, "Its values came from…". |
| Save and Check Label | Product Found’s button when a panel photo has been added: it saves the food and queues the label check. Without a panel photo the button is "Save". | "Check Label" as the button, "Save and Check". |
| Check Label | The review of a label check: its title, with the saved and scanned values side by side. "Check the photo" flags a change of more than 20 %. | "Check the Label", "Correction", "Compare" as the title. |
| Label check | A To Review row for a saved food’s check: "Label check: Oikos Yogurt". Its status reads "The label matches", "1 difference to check", "N differences to check" or "Check the label". A check that matches is cleared by itself. | "Correction", "Verify". |
| Apply Scanned Label | Check Label’s default button, which applies at once and can be undone: the food takes the scanned values and serving and keeps the values the scan didn’t read. | "Apply", "Update", "Accept". |
| Keep Saved Values | Check Label’s other button: the food keeps its values and the check is dropped (undoable). | "Dismiss", "Ignore", "Reject". |
| To Review | Foods’ section of scans that wait to be read or reviewed, with their count, "To Review (2)". The Foods tab and sidebar badge counts those that need you. | "Pending", "Queue", "Inbox". |
| Restaurant | A saved restaurant and its menu, as the thing listed, renamed and deleted: "Restaurants", "Save Restaurant", "Rename Restaurant…", "Delete Restaurant…", "Show Restaurants". | "Chain", "Venue", "Saved Menu". |
| Restaurant Foods | The search section, in Foods and Add Food, of foods from saved menus that aren't in My Foods (or differ from their copy there). | "Menu Items", "Restaurant Items". |
| Menu | One restaurant's foods: "Add to Menu", "Replace Menu", "Import Newer Menu…", "Search Menu". In running text it never means an app menu: name the command instead. | "List", "Catalogue"; "menu" for an app menu in running text. |
| Import | The verb for reading a file or link from outside the app, to check before saving: "Import Restaurant Menu…", "Import Recipe…", "Import Recipe File…", "Import Newer Menu…". Copying a food into My Foods is "Add to My Foods", and loading a backup is "Restore". | "Upload", "Load"; "Scan" for a file or link. |

## What never changes

- Raw values (`MealType` and other enums), `UserDefaults` keys, accessibility identifiers, backup file names, CSV headers and JSON keys (`docs/backup-format.md`).
- Siri invocation phrases (`HealthShortcuts`), unless one is wrong. Titles, prompts, dialogs and spoken answers follow the rules.
- Apple Health's own names ("Active Energy") and Apple's permission names.

## Out of scope

Reference food names and attributions, What’s New’s notes (commit subjects, in English), `Credits.rtf`, UI test seed data (`UITestSeed*`), stub-only buttons, log messages, and identifiers. The README and `docs/` follow the [writing guide](writing-guide.md) instead.
