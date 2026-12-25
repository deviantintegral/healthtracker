# HealthTracker

A multiplatform SwiftUI health tracking app for iOS and macOS (deployment target 27.0 for both), with a small Apple Watch companion (watchOS 26.0). It has three parts:

- `Packages/HealthCore`: Foundation-only logic, built and tested on Linux.
- `Packages/HealthStore`: Apple-only persistence. It owns the SwiftData schema, migration plan and `ModelContainer`, and imports no UI frameworks.
- `Packages/LabelScanning`: Apple-only nutrition label scanning with Vision and Foundation Models. It imports no UI frameworks and makes no network calls.
- `Packages/HealthSync`: Apple-only Apple Health sync (HealthKit). It is linked into the iOS app only. See [Health integration](#health-integration).
- `Packages/HealthIntents`: Apple-only Siri, Shortcuts and Spotlight support (App Intents and Core Spotlight). It imports no UI frameworks or HealthKit. See [Siri and Shortcuts](#siri-and-shortcuts).
- The watch app (`HealthTrackerWatch/`): a SwiftUI companion embedded in the iOS app. It links HealthCore only, not its `HealthCoreReferenceData` product, so it carries none of the bundled food and barcode files. See [Apple Watch](#apple-watch).
- The app (`HealthTracker/`): a native SwiftUI shell. iOS has a tab bar (a sidebar on iPad) with Today, Log, Foods, Weight and Trends, with a Settings button at the leading edge of Today's bar. macOS has a sidebar window with View menu commands (⌘1–⌘5 for the sections, ⌥⌘1–⌥⌘5 for the Trends range), a Settings window (⌘,), undo and redo for data changes, and multiple windows that restore their state. On the Mac and on iPad in regular width, each section has an inspector column on the right (View > Show/Hide Inspector, ⌃⌘I, or the toolbar button), shown in new windows: in the Log it edits the selected entry's meal, date and amount or meal's time, type and note in place, saving each change as one undo step, where iPhone uses sheets. In Foods, the inspector shows the selected food's details (a recipe's photo and ingredients, a reference food's nutrients), with Edit… for its editor. In Weight, it edits the selected weight in place; a weight from Apple Health is shown read-only. In Today, selecting a row or figure explains where its number came from: the foods behind a nutrient or the day's energy, the sum behind Calories Remaining, the source of Active Energy, and since when the Daily Goal applies; selecting a food or meal in Today's log edits it as in the Log.

On iPhone and iPad, which have no Edit menu, a banner at the bottom offers Undo after every delete or destructive edit ("Deleted Rolled oats", "Deleted Breakfast", "Dismissed Scan", "Merged 2 Foods into Oikos Yogurt", "Updated Peanut Butter", "Cleared Weight Goal"). It goes after 5 seconds, when you swipe it down or when you leave the screen (with VoiceOver or Switch Control on it has no timer and stays until you dismiss it), and as soon as anything else changes, so its Undo only ever undoes that change. On every platform, deleting a food or recipe that a recipe contains or that has been logged asks first and says how many recipes and logs use it; deleting a meal asks as before. The food form, the recipe editor, a scan's review and recipe import ask "Discard Changes" or "Keep Editing" before Cancel (or Escape on the Mac) throws away unsaved changes, and can't be swiped away while they have any; an untouched form closes at once.

The sections are placeholders until the feature plans fill them in.

### Logging meals

Each day in the Log shows an empty Breakfast, Lunch, Dinner and Snack, one for each type the day hasn't logged yet, so logging a meal starts with its Add Food. An empty meal isn't stored: the meal is saved together with its first food (picked from the list or scanned), as one undo step. An empty meal shows only its name, with no time or energy, until you give it a time with Edit Meal…. Today the saved meal gets the minute its first food was added. On other days it gets the type's typical time: Breakfast 8:00, Lunch 12:00, Snack 15:00, Dinner 18:00. A saved meal with no foods (its last food deleted, or synced that way) stays, and counts as that type logged.

The day bar names the day ("Today", "Yesterday", "Tomorrow" or "Tue, Dec 15", with the year for other years); choose it to pick a day from a calendar, use the Previous Day and Next Day buttons, or on iPhone and iPad swipe the bar left or right. Below it, one line shows the day's calories: eaten and left ("616 kcal eaten · 1,734 kcal left"), eaten and over, or only eaten when the day has no goal. Left is the same figure as Today's Calories Remaining for that day. Meals are listed by time, whatever their type, so a 3 pm snack shows above a 6 pm dinner; empty meals sit at their type's typical time, or the time you set.

The + on Today and the Log is a menu: Add Food to the meal for the current hour (that type's latest meal on the day shown, else its empty meal), Quick Calories… for the same meal, then New Meal…. On the Mac, File > Add Food to ‹Meal›… (⇧⌘A) does the same for the Today or Log shown in the focused window.

When a search in Add Food finds nothing, it offers New Food, named from the search, and Scan Food: a food you can't scan (a restaurant meal) is typed in, saved, and goes on to its amount. "No Foods" offers the same two. On iPhone and iPad, deleting a logged food in the Log shows "Deleted Banana" (or "Deleted 2 Foods") with Undo; on the Mac, Edit > Undo Delete Food does the same.

New Meal… (File > New Meal, ⌘N on the Mac) adds an extra meal, such as a second snack or one at a set time. Its form asks for a time (the day is the one the Log shows), a type and a note, and its Save goes straight on to Add Food for the meal, which is saved with its first food. If you cancel Add Food, the meal stays in the Log unsaved, with that time, type and note. Edit Meal… on an empty meal sets its time, type or note the same way. Unsaved meals belong to the window and the day shown: they're dropped when the Log moves to another day or the window closes.

### Quick logging

Repeat meals take a tap or two:

- **A whole meal in one Add Food.** Add Food's subtitle says where it logs to ("Lunch · Today", "Dinner · Yesterday"; a caption row on the Mac). After each food it stays open, back at the list with "Logged Oats" and Undo, so the next food is one pick away (after a log from a search, iPhone keeps the cleared search field ready to type the next one; on iPad the search ends, so one tap on Done closes Add Food); Cancel becomes Done once something is logged. Undo removes only the latest food, and the banner goes as soon as anything else changes, so it never undoes something else. Later foods go into the meal the first one made.
- **Search All Foods.** Add Food's search covers My Foods and the Reference Foods, as its footer says ("…and 22,000+ Reference Foods from Health Canada, USDA and UK data"). Results come with My Foods first, then Restaurant Foods when a [saved menu](#restaurant-menus) matches, then Reference Foods with each one's source. A search shows "Searching Reference Foods…" until they're in.
- **One-tap logging.** Every food row shows the amount it would log and its energy ("175 g · 146 kcal"). Recent and Favourites rows also have a log button that logs that amount at once, with the same banner and Undo; tapping the row still opens the amount screen.
- **Recent and favourite foods.** While its search is empty, Add Food shows Favourites (foods you starred) and Recent (the last 10 distinct foods logged, from the latest 200 entries) above My Foods. Choosing a food opens the amount screen: a number and a unit. The unit picker offers grams, millilitres and the food's named sizes: its serving ("Serving (30 g)"), its package ("Package (500 g)") and its other sizes ("1 cup (244 g)"). Millilitres are offered when the label is per 100 ml, or when one of the food's own sizes measures both a weight and a volume, such as the Canadian Nutrient File's "250 ml" of milk weighing 257.819 g; that measured ratio converts between them, never a guessed density. For a named size, a stepper beside the number moves by ½, and you can type any amount, such as 1.5. Picking a named size starts at 1 of it; picking grams or millilitres shows the amount so far in that unit. The screen starts at the amount you logged last time, in the unit you used, if it still fits the food's label; else 1 of the label's serving; else 100 ml for a drink with a measured volume (its name says milk, juice, coffee and so on); else 100 g or 100 ml. Below the amount it previews energy, protein, carbohydrate and fat. Log saves it, in the unit shown: a logged food reads as the amount multiplied out, with its weight or volume: "2 slices · 70 g" for two of a 35 g "1 slice", "1½ cups · 350 g" for two of "¾ cup (175 g)". A size with no weight is named for the amount in the unit picker ("slice", then "slices"). A source's portion name is tidied where it's shown, never where it's stored: the Canadian Nutrient File's "amount to make 250ml" reads "Makes 250 ml", and FNDDS's add-in amounts ("Guideline amount per fl oz of beverage") aren't offered as units. Plurals follow English rules only, as the names are English (a size the rule can't count reads "2 × 355 ml can"). Star foods in Foods (context menu, a leading swipe on iOS, or the Food form) or in the Log (a logged food's context menu), and filter Foods to favourites.
- **Quick Calories.** For a meal with no label to enter, Log Quick Calories… takes a name, Energy and servings (and, optionally, protein, carbohydrate and fat) and logs them straight into the Log, without creating a food: the entry's energy is the Energy per serving times the servings. It's in Add Food (its toolbar button, and in the No Foods and no-results states), a meal's menu and, on the Mac, Food > Log Quick Calories… (⌥⌘E). The Apple Watch's Log page has a Quick Calories number pad too (energy and servings only). It counts in the meal and the day's totals, CSV export, Apple Health and backups like any entry, and Log Again, Copy and Paste and Move keep it a quick entry. Edit Quick Calories… (the sheet on iPhone, the inspector on the Mac and iPad) changes its name, energy, servings and macros, each as one undo step. Save as Recipe leaves it out, and it isn't a food, so it never shows in Recent or Foods.
- **Log Again.** Log Again Today on an entry, or Log Meal Again Today on a past meal's menu, adds it to today's meal of the same type, creating that meal if needed. On today's entries it adds another copy to the same meal. From another day the Log stays put and confirms where it went, with a Show Today button. The confirmation goes after 5 seconds, on a swipe down (iPhone and iPad) or when you move to another day. Re-logged entries use the food's current label, or the old entry's snapshot if the food was deleted or the amount no longer fits.
- **Copy, cut and paste.** Copy or Cut a logged food from its context menu (with several selected on iPad and the Mac, all of them), or Copy Meal from a meal's menu. Paste, in any meal's menu (empty meals too) or a food's context menu, adds the foods to that meal on whichever day it is, keeping the meal's type, time and note. Copies go after the meal's foods, use the food's current label (as Log Again does) and can be pasted again. Cut foods stay where they are, dimmed, until pasted; Paste then moves them, keeping their logged time, so they sort among the meal's foods by it. There is no Cut Meal. The clipboard is held in the app (shared by its windows), not on the system pasteboard.
- **Move To.** A logged food's context menu has Move To, listing the day's other meals (saved and empty, with the time when two share a name). Choosing one moves the food (or the selected foods) there, keeping its logged time, as one undo step ("Undo Move"); a meal left with no foods is deleted. On the Mac, Food > Move To lists the same meals, with ⌃⌘1 Breakfast, ⌃⌘2 Lunch, ⌃⌘3 Dinner and ⌃⌘4 Snack (each type's latest meal, else its empty meal).
- **Change a food's meal or day.** Edit Amount… (the sheet on iPhone, the inspector on the Mac and iPad) also has Meal and Date fields. A change moves the food into that day's latest meal of that type; with none, into the window's unsaved meal of that type (saved with the food, at its time and with its note, as Move To does); else into a new one saved with it (at the old meal's time of day for the same type, else where that type's empty meal would be). Either way it's one undo step. The time is the meal's: change it with Edit Meal…. After a move to another day, the Log shows that day.
- **From a logged food to its food.** A logged food's context menu has Add to (or Remove from) Favourites. On iPhone, the Edit Amount sheet has it too, with Edit Food… (Edit Recipe… for a recipe), which opens the food over the sheet; what's already logged keeps its values. Both are absent for quick calories and once the food was deleted. Delete from Log, at the end of that sheet and of Edit Quick Calories, deletes the logged food at once and offers Undo.
- **Drag between meals (Mac).** Drag a logged food (with several selected, all of them) onto another meal on the same day, onto its header, a food or Add Food, saved or empty, to move it there. Hold Option while dropping to copy it instead: the copies are logged again after the meal's foods, as Paste does. Dropping a food on its own meal does nothing, and a meal a move leaves with no foods is deleted. Undo reverses a move or copy ("Undo Move", "Undo Paste"). Cut, Copy and Paste do the same from the menus and the keyboard, and on iPhone and iPad, where the Log has no drag and drop.
- **On the Mac**, select entries or meal headers in the Log: Edit > Copy (⌘C) and Cut (⌘X) act on the selected foods (Copy on a selected meal header when no foods are selected), and Paste (⌘V) pastes into the selection's meal; with nothing selected, or a selection across meals, Paste is disabled. Their titles say what they act on ("Copy 2 Foods", "Paste into Lunch"). ⌘C with foods selected copies only those foods, not their whole meal: select the meal's header, or use Copy Meal, for that. They work while a window shows the Log with no sheet open and no inspector field being edited; elsewhere ⌘C, ⌘X and ⌘V edit text as usual. The Food menu has Log Again Today (⌘D), Log Meal Again Today (⇧⌘D) and Add to / Remove from Favourites (⌥⌘L; not ⇧⌘L, which is the system's Search With Google service) for the Log or Foods selection. Each can be undone.

### Recipes

Build a dish from foods you already have and log a portion of it like any other food:

- **Build.** File > New Recipe (⇧⌘N) or the Foods toolbar's New Recipe opens the recipe editor: a name, how many servings it makes, an optional cooked weight, and ingredients (each a food and an amount, added from a searchable picker). A live summary shows nutrition per serving. Recipes show in Foods with a fork-and-knife marker ("Recipe · 4 servings · 350 kcal per serving") and always open in the recipe editor; their nutrition is derived, so it is read-only.
- **Photo and rating.** The recipe editor's first section holds a photo of the dish and an optional rating of 1 to 5 stars. On iPhone and iPad, take the photo or choose it from the library; on the Mac, the photo has Scan Food's photo buttons (Choose File…, Choose from Photos…, and Take Photo… when a camera or nearby iPhone is available, then Replace and Remove), and photos can be dropped or pasted onto the editor. Tap a star to rate, and tap the same star again to clear it; on the Mac, a focused rating also takes 1 to 5, 0 and the arrow keys. VoiceOver reads the rating as one adjustable element. Both are saved with the recipe, in the same undoable change, and Foods shows the photo and the stars ("★ 4"). The photo is kept at 1024 px on the longest side (JPEG), like a scanned food's front photo. Show Photo in the Foods list's context menu opens it in Quick Look, as does clicking or tapping the photo in the editor.
- **From a meal.** Save as Recipe… in a logged meal's ••• menu turns its foods into a new recipe. On the Mac and on iPad in regular width, select foods of one meal and choose Save as Recipe… from their context menu to use only those (selecting the meal's header takes the whole meal; a selection across meals can't be saved as one recipe). On the Mac, Food > Save Meal as Recipe… (⌥⇧⌘R) does the same for the selection. The recipe editor opens with each food and its logged amount as an ingredient, in logged order (repeats stay separate), 1 serving, and the meal's note as the name, or its type and date ("Lunch, 6 Dec"), selected so typing replaces it. Where Apple Intelligence is available, the on-device model then suggests a dish name from the foods ("Chicken Caesar Salad"), which replaces the default only if you haven't changed the name; without it, or if it fails, the default stays. A food deleted since it was logged stays as "Name (deleted)" with the values it was logged with. Ingredients use the foods' current labels, so the recipe's nutrition can differ from the meal's. Nothing is saved until Save, and the meal itself never changes.
- **Nest.** A recipe can be an ingredient of another (a sauce in a pasta dish). The picker leaves out the recipe itself and any recipe that contains it, so a recipe can never contain itself.
- **Recalculate.** Saving a recipe, or editing any food in it, recalculates every recipe that contains it, nested ones included, in one undoable change. Logged portions don't change: each entry is a snapshot. If a food's new label can't convert an ingredient's amount (for example 80 g, after the serving loses its weight), that ingredient keeps its previous values and the recipe's row in Foods says "Check amount: <ingredient>" until the amount is fixed in the recipe editor or the label is changed back.
- **Log.** A recipe logs by the serving, starting at 1; one with a cooked weight can also be logged in grams. An ingredient that doesn't list a nutrient others do makes that nutrient incomplete ("≥") in the recipe and on Today after a portion is logged.
- **Delete.** Deleting a food keeps it in the recipes that used it as "Name (deleted)", with unchanged nutrition. Deleting a recipe keeps its logged portions.
- **Method and source.** Every recipe has a Method (plain text steps) and a Source link in the recipe editor, after its nutrition. A valid link shows Open Link, which opens it in the browser; the app never downloads a stored link by itself. A link that isn't a web link disables Save. Both sync, back up and undo with the rest of the recipe, and Merge Foods fills them from a merged recipe when the kept one has none.
- **Share.** Share… (in the recipe editor and a recipe's context menu in Foods; File > Share Recipe… on the Mac, in a share submenu with no shortcut) sends one recipe as a `.htrecipe` file by AirDrop, Messages, Mail or Files. The file holds the recipe (servings, cooked weight, method, source link and photo), every recipe nested in it, and every food its ingredients use, with their nutrition and barcodes. It leaves out what's yours: notes, favourites, ratings, dates, and the photos of plain foods. A recipe with an ingredient it can't convert, or that would contain itself, can't be shared until it's fixed. File > Import Recipe File… (⌘O) or Foods > Import > Import Recipe File… opens a received file, and so does opening it from Files or the Finder. A review sheet shows the recipe and its nutrition before anything is saved. Foods are reused, never overwritten: a reference food comes from the app's own copy of it, a food with the same barcode is your own, and a food that looks like one of yours is used only if you choose it; anything else is added as a new food. The recipe is always added as a new recipe, even when one has the same name. The whole import is one Undo step. Nothing leaves the device except through the share sheet you pick.

### Recipe import

Start a recipe from a recipe web page or from photos of one, instead of adding each ingredient by hand: Import > Import Recipe… in the Foods toolbar, or File > Import Recipe… (⌥⇧⌘N) on the Mac.

- **From a link.** Paste the page's link (there's a Paste button; on the Mac you can also drop or paste a link on the sheet). The app downloads that one page itself, over https, with no cookies kept: there's no server, account or fee. Most recipe sites include a schema.org recipe block for search engines, and it is read directly, with no AI. A page without one is read from its text by the on-device model. Pages built only with JavaScript may show "No recipe found".
- **From photos.** Take or choose photos (a cookbook's ingredients and method pages, in order), from the camera, Photos or files; on the Mac also drop or paste them, or use Continuity Camera. Vision reads their text and the on-device Foundation Models model picks out the title, yield and ingredient lines, as for label scanning. Photos are never kept.
- **Review.** The recipe editor opens pre-filled with the name, servings, ingredients, method and (for a link) the source link. Each line is matched to one of your foods or a reference food only when there's a single exact match whose serving sizes fit the amount (no guessed densities: a volume fits a food only through its own measured size, such as a reference food's "250 ml"; cups and spoons are metric, 250, 15 and 5 mL). A matched ingredient shows the line it came from. Other lines stay under Needs a Food: choose one from the picker (which starts with the line's food words and fills in its amount when it fits), or remove the line. Save stays off until every line has a food. Nothing is saved until you tap Save.
- **Without Apple Intelligence.** Link imports with a recipe block work fully. Otherwise only lines that start with an amount are read, and the editor says so.

Parsing, matching, the recipe block reader and the method splitter are deterministic code in HealthCore, tested on Linux. UI tests use `-stub-label-scanner YES`, which also stubs the page download with a sample page.

### Restaurant menus

Import a restaurant's own nutrition information once, then search and log its foods. The app ships no restaurant data: you give it the file or link. It's read on the device by fixed rules, and nothing is saved until you've checked what was found.

- **What you can import.** A nutrition PDF that has text, or a link to a restaurant's nutrition page or PDF, holding a table with a calories column. A page about one food also works when it lists calories and at least two other nutrients.
- **Getting it in.** File > Import Restaurant Menu… (⌥⌘O on the Mac), or Import > Import Restaurant Menu… in the Foods toolbar, opens the Restaurant Menu sheet. Paste a link and tap Import, use the Paste button for a copied link or PDF, or use Choose PDF…. HealthTracker is also registered to open PDFs, from Files, a share sheet or the Finder, and reads one as a menu. On the Mac you can also drag a PDF onto Foods, or drop or paste (⌘V) a link or PDF on the sheet.
- **Links.** The page is rendered off screen, so menus built by JavaScript are there. The visible text is read first; only when it has no nutrition are collapsed sections that mention some opened and read again. The app doesn't click, scroll, fill in choices or follow links to other pages. A link that serves a PDF is read as a PDF.
- **Check before saving.** The preview shows the restaurant's name, how many foods were found, each column's header and what it was read as, the foods to check (such as energy that doesn't fit the macronutrients) and then every food under the menu's headings. Change what a column holds (a nutrient, Serving Size or Not Used) and the foods update. Where Apple Intelligence is available, the model may suggest a nutrient for a column no rule recognises, marked Guess; it never reads or changes a value. Without it, the preview says which of those columns weren't read. Foods the menu gives no serving weight for are logged in servings only. Single values can't be edited here: edit the food once it's in My Foods.
- **Saving.** Save Restaurant keeps the whole menu. When the name matches a saved restaurant, the button is Add to Menu (foods with the same name and serving are updated, the others are added or kept; when a menu lists the same name and serving under several headings, the heading tells them apart), and Replace Menu… removes what the import doesn't have, after asking. Both can be undone.
- **Restaurants.** With a menu saved, Foods has a Restaurants row at the top (View > Show Restaurants, ⌃⌘R on the Mac). Choose a restaurant to see its menu, with search, where it came from and when. Rename, Import Newer Menu… and Delete Restaurant… are in the list's context menu and the menu screen's Restaurant Actions button, and on the Mac in the Food menu (⌃⌘E, ⌃⌘O, ⌃⌘⌫). Changing or deleting a restaurant never changes your foods or logs.
- **Search and first use.** Searching Foods or Add Food shows a Restaurant Foods section after My Foods, up to 25 foods matched on the food's or restaurant's name. Menus aren't searched by the recipe ingredient picker, Siri, Spotlight or the Apple Watch. The first time you use a food (in search, or from a restaurant's menu, where Food > Add to My Foods… is ⌥⌘K), Check Nutrition shows its values, offers any food of yours that looks like it (Use Existing), and copies it into My Foods, with the restaurant as its brand. From then on it's found under My Foods.
- **When the menu changes.** If a food's copy and the menu differ (a newer import, or your own edit), the food shows under Restaurant Foods again, and Check Nutrition lists the differences: Update My Food gives your food the menu's values, Add as New Food keeps both. Past logged foods don't change.

**Not supported:** scanned (image-only) PDFs and photos of printed menus, nutrition calculators, and pages that need a location, a choice or a login. PDFs over 20 MB or 200 pages are refused.

**Known limits**, from trying a handful of Canadian restaurants' files and pages on a Mac VM. Check the preview against the source.

- Some columns are Not Used on purpose, and the model is never asked about them: salt (it isn't assumed to be sodium), net carbohydrate, sugar alcohols, calories from fat, points, vitamins in IU, two nutrients in one column, and a printed unit that can't be right (cholesterol in grams). Percent daily values aren't read either. You can choose a nutrient for such a column in the preview, but the numbers are read as the column states them, so check them first.
- A cell that isn't one amount, such as two sizes ("300/600"), a percentage or a unit that doesn't fit the nutrient, is left out and the food is flagged.
- A nutrient column whose header is missing on some pages leaves those foods without it, and nothing flags that.
- Headings turned sideways aren't read, and a heading that's missed leaves foods under the one before. Foods that then look alike are flagged.
- Values are taken as printed, including a mistaken 0. Some mistakes, such as sugars above carbohydrate, are flagged.
- Some pages give only a few values for a food, and some list foods without any, or link to a PDF: import the PDF's own link.

Nothing here has been tried on a physical device, and column suggestions have only been tested with a stand-in for the model.

**Privacy.** A link is loaded on your device, with no server, account or fee in between. Loading it runs that site's scripts, and the site sees a visit as it would from a browser. The page's cookies and cache are dropped afterwards. A PDF file is read where it is, and isn't kept. A build with Private Cloud Compute turned on (`HEALTHTRACKER_PCC`) may send an unrecognised column's header and up to three of its cells to it.

The parsing, checks and search are in HealthCore's `RestaurantMenus/`, tested on Linux with invented menus; page loading and PDF extraction are in `HealthTracker/RestaurantImport/`. UI tests use `-stub-label-scanner YES`, which renders sample pages instead of using the network.

**Evaluating real files.** `HealthTrackerTests/MenuImportEvaluationTests.swift` reads the PDFs in a folder, and the links in its `links.txt`, and writes a table and every food it read to the folder's `output/`. CI doesn't run it, and the files are never committed. It runs the fixed rules only, not the model. The Mac app is sandboxed, so put the folder in its container (a relative path starts there):

```sh
TEST_RUNNER_MENU_IMPORT_EVALUATION=<folder> xcodebuild test -project HealthTracker.xcodeproj -scheme HealthTracker \
  -destination 'platform=macOS' -only-testing:HealthTrackerTests/MenuImportEvaluationTests \
  CODE_SIGN_IDENTITY=- CODE_SIGNING_REQUIRED=NO DEVELOPMENT_TEAM=""
```

### Reference foods

The app ships a read-only catalogue of 22,443 foods (`ReferenceFoods.json` in HealthCore's `HealthCoreReferenceData` product, about 10.3 MB) from the Canadian Nutrient File, USDA FoodData Central and the UK's CoFID (see [Data sources and licences](#data-sources-and-licences)). It makes no network request for them.

- **What's included.** Every row of each source that states an energy value: staples, and also mixed dishes, fast and restaurant foods, snacks, breakfast cereals, baked goods, soups and sauces, baby foods and alcoholic drinks. From USDA's FNDDS (Survey Foods) come 5,431 foods as Americans eat them, such as stir-fries, sandwiches, cheeseburgers and lattes, with household portions such as "1 cup" or "1 cheeseburger" in grams. They're US recipes, tagged as such, and never merged with USDA's other rows even where they overlap. Some rows name a brand: CNF's manufacturer-supplied rows and USDA's branded rows are old manufacturer data, shipped as published and tagged with their source like every row. CoFID rows "weighed with" bones, skin or stones (or "weighed as" whole fruit) give values per 100 g of the food as weighed, which their names say. Left out are the 84 rows without an energy value (33 CoFID rows, mostly spices and stock cubes, 50 USDA Foundation Foods, and FNDDS's "Milk, human", which has no nutrients) and the two CoFID rows that share one food code. Values are kept exactly as published. A portion named only by a volume (CNF's "250 ml", USDA's "1 cup", "1 fl oz" or "1 tbsp") also records that volume, so the food can be logged in millilitres through its measured weight: CNF's millilitres as published, USDA's customary units at their US definitions (1 cup = 236.588 ml). A qualified measure ("250 ml chopped", "1 cup, diced"), a container ("1 can (284 ml)") or a dry amount ("amount to make 250ml") keeps its weight only. CoFID's trace ("Tr") becomes 0 and "N" becomes unknown; its carbohydrate excludes fibre, so UK foods show "UK figures exclude fibre."
- **Search.** Searching Foods, Add Food or Add Ingredient shows a Reference Foods section after your own foods. In Add Food, your own foods are listed closest name first ("milk" finds Milk, then Milk, 2%, then Oat Milk), then favourites, then the foods you logged most recently. Reference Foods show up to 50 matches, each tagged Canada, USDA Foundation, USDA SR Legacy, USDA Survey or UK, best matches first and then your region's source first. When the best matches don't all fit, the places are shared between the sources, so each source's closest match is shown. Within USDA, survey foods come after USDA's other foods of the same match, so a dish doesn't push out an ingredient. Processed forms (condensed, dried, powdered, instant, mixes and the like) come after plain ones of the same match and source, unless you search for that word. A plain search for a common staple ("milk", "egg", "rice", "apple", "orange juice" and about a dozen more) first shows its everyday forms, such as fluid 2% milk, your region's source first; the list is HealthCore's `EverydayForms`. Where a source puts a group before the food's name (Health Canada's "Grains, barley, pearled" or "Fish, salmon", USDA's "Beverages, tea"), the row ranks as if the name started with the food, so it isn't listed below dishes that merely name the food first; the groups are HealthCore's `GroupPrefixes`. Survey foods also match by their category: "chicken stir fry" finds the dishes in "Stir-fry and soy-based sauce mixtures", after every match by name. Values are never merged across sources.
- **Energy for one item.** A Reference Food's row shows the energy of one item of the food when its source has such a portion ("95 kcal per 1 medium fruit (182 g)" for the Canadian apple): the first portion that is a single counted thing, preferring a medium or regular one, and never a cup, a weight, a container, a whole dish or a yield. Other rows show energy per 100 g. It's the source's per-100 g value for that portion's weight; the amount screen still opens as described above.
- **Copy on first use.** Logging a reference food, adding it as an ingredient, starring it, or Add to My Foods (⌥⌘K on the Mac) copies it into an ordinary Food that remembers its source (`Food.referenceID`). Later uses reuse that copy, and its Food form shows a read-only Source row. Edit the copy like any other food. Merging a copy into another food keeps the kept food's own source (none, for a food you typed), so the reference food shows in search again.
- **Credits.** Settings > About > Food Data Sources, and Help > Food Data Sources on the Mac (whose About panel also names the sources), show each source's citation, licence, attribution and no-endorsement statement.

### Weight goal

Settings > My Goals sets a **goal weight** and, optionally, a **target date**. The goal is stored, not worked out, and every number below is an estimate: HealthTracker uses about 7,700 kcal per kg of body change, and real bodies vary.

My Goals starts with the goal you change most: Daily Calorie Goal, then Weight Goal, what the goal means (the recommendation or projection, with Use This Goal, which sets the Daily Goal above), Profile and Goal History. Set a Goal on Today and Trends, and Today's Daily Goal row once a goal is set, open it directly.

- **Recommendation.** With a target date, the section says the daily goal that reaches the goal weight by then, for example "To reach 70.0 kg by Mar 12, set your daily goal to 1,850 calories.", and **Use This Goal** saves it as today's daily goal. Nothing changes until you tap it, and it can be undone.
- **A date out of reach.** The app never recommends, or projects from, a daily goal of zero or less. When a target date would need one, the section gives no number: "You can’t reach 70.0 kg by Jan 16, 2027 by eating less. Choose a later target date.", and offers the earliest later date as one tap (the earliest with no warnings; when none clears them, the earliest that a goal above zero reaches). When no date within 2 years would do, it says only that the date can't be reached with a daily goal above zero. Low goals above zero are still recommended, with their warnings.
- **Projection.** Without a target date, it starts from today's daily goal and says when you would reach the goal weight ("around Mar 12"), that your weight isn't moving towards it, or that it would take more than 2 years.
- **Maintenance** is the daily energy that keeps your weight steady. It is learned from the last 28 days when at least 21 of them have food logged and the weigh-ins span at least 14 days: average intake, adjusted by the change in the weight trend. Otherwise it is estimated from the Profile (Mifflin-St Jeor resting energy times 1.2, for little exercise). The section says which one it used: "Your maintenance is currently estimated to be about 2,090 calories a day, from your last 28 days." or "…from your profile." Add your birth date, sex and height in Profile in Settings > My Goals, or tap **Fill from Apple Health** (iPhone and iPad), to get an estimate before there is enough history.
- **Warnings** appear beside the Daily Goal field and the recommendation, and never stop you saving or using a goal: a goal below 1,200 kcal a day (1,500 when the profile's sex is male), and a goal that would change weight faster than 1% of body weight a week. Each goal gets one row that says why the number is a concern. When a later target date would clear a recommendation's warnings, the result offers the earliest such date within 2 years as one tap ("Change Target Date to May 30", with the daily goal it would recommend). It changes only the target date; Use This Goal is still your choice.
- **Birth Date and Target Date** are optional rows with Add. Each is saved only once you pick a date and choose Done (Cancel saves nothing), so no made-up date feeds the estimate, and the picker's Remove clears it.
- **Goal Reached** replaces the progress line once the weight trend is within 0.5 kg of the goal weight.
- **Where it shows.** Settings > My Goals; Trends (a dashed goal line on the weight chart and a progress line); Weight (a progress header); and the Apple Watch's Weight screen. Progress is measured from the trend weight (the smoothed weight Trends draws), so the progress line names it: "Trend 79.6 kg · 2.4 kg to go · by Mar 12", "… Projected Mar 12" or "Goal Reached · Trend 75.2 kg", and My Goals says "2.4 kg to go from your trend weight of 79.6 kg". It is worded in one place (`WeightGoalText`), so all of them agree. The Weight header shows the trend weight in large type with the goal beside it, a bar from the start weight to the goal, the progress line and the change since the goal was set ("Down 2.4 kg from 82.0 kg"); tapping it opens My Goals (on the Mac, the Settings window). With weigh-ins but no goal, the header shows the trend weight and Set a Goal. My Goals' footnote rounds maintenance to the nearest 10 kcal.

The maths (maintenance, recommendation, projection, warnings, progress text) lives in HealthCore's `Goals/` and is tested on Linux. The goal and profile are written through `WeightGoal.set`/`clear` and `UserProfile.update`, and screens read them through `WeightGoalStatus.load`.

### Reminders

On iPhone and iPad, Settings > Reminders turns on a daily notification for Breakfast (9:00), Lunch (13:00), Dinner (19:00) and Weight (8:00). All are off until you turn them on, and each time can be changed. The app asks for notification permission when you turn on the first one.

- **Skipped when already logged.** A meal reminder is skipped if that meal is already logged today, and the Weight reminder if a weight is logged, including weights from Apple Health and meals synced from your other devices once they arrive.
- **Tapping one** opens Add Food for today's meal of that type (a cancelled Add Food leaves no empty meal), or Log Weight with the weight field ready to type in. If a form is already open (New Meal or Edit Food, say), the reminder doesn’t replace it: its own form opens when that one closes.
- **iPhone and iPad only.** The Mac has no reminders, so you aren't notified twice.
- **Kept on the device.** The settings aren't synced or in HealthTracker's own backups, so restoring one of those doesn't bring them back. A device backup can bring the settings back but not the notification permission, so they show as off until you turn them on again.
- **Planned 7 days ahead.** Notifications are scheduled for the next 7 days each time the app opens, so if you don’t open HealthTracker for 7 days, they stop until you come back. Settings > Reminders says so.
- **Notifications off.** While notifications are off for HealthTracker, Settings > Reminders says so, links to the app's page in iOS Settings, and disables the switches and times. They keep their values for when notifications are back on.

### Welcome and tips

The first time HealthTracker opens on a device, a welcome sheet appears (but see **A second device**, below). Existing users see it once after updating. It has an intro, a note on privacy (your data stays on your devices, and in your own iCloud account when sync is on, with no accounts or servers) and the medical disclaimer. Then come optional steps, each showing "Step 2 of 3" (of 4 with the Apple Health step), and Skip Setup (on the trailing side on iPhone and iPad, Escape on the Mac) closes the welcome at any point:

- **Apple Health.** iPhone and iPad only, and only when Health is available and not connected yet. Connecting imports your weights, and fills your empty birth date, sex and height from Apple Health (Edit > Undo Update Profile reverses it), before the next step. That can take a minute, so the page shows "Connecting to Apple Health…", and Back, Skip Setup and swiping the welcome away are unavailable until it finishes.
- **Units.** Pick the energy and weight units.
- **Profile.** Current Weight, prefilled with your latest weigh-in and where it came from ("From Apple Health, Dec 15"), then birth date, sex and height. A changed weight is logged as a weigh-in; changing it again on the same visit corrects that weigh-in instead of adding another, and an unchanged one logs nothing.
- **Weight Goal.** A Goal Weight and Target Date, with the recommendation right under them and Use This Goal to set the daily goal, or the Daily Goal field for a goal without a target date. Show Tips is at the bottom. The last button reads Skip until something is entered, then Done.

A number field saves when you leave it, so Continue, Back and Done keep a number you just typed. Skip Setup, and Skip on the last page, would lose it, so they ask first: "Are you sure you want to skip setup?", with Cancel to go back and Skip to close the welcome without it. Anything saved before that stays.

With Show Tips on (the default, also when you skip setup), one tip appears on each of Today, Log, Foods, Weight and Trends the first time you open it. A tip closes with its close button. Settings > About > Show Tips turns every tip off or back on (on the Mac too), and so does Show Tips on the welcome's last page. Turning tips back on doesn't show again the ones you closed.

- **A second device.** With iCloud sync on, the first launch first shows "Syncing with iCloud…", with Set Up Now, until everything in iCloud has downloaded. Then a Mac goes straight to the app, and iPhone and iPad offer only the Apple Health page (nothing if Health is unavailable or connected). A line under it says "This can take a minute.", and after a minute that the first sync can take a while; without a network it says you're offline. The full welcome opens by itself only if iCloud is unavailable or has none of your data; otherwise HealthTracker keeps waiting until you choose Set Up Now. Quit during the check, and the next launch checks again. With data already on the device from before the check there is none. Builds without iCloud sync never check.
- **Data arriving while you set up.** If your data from another device finishes downloading while the welcome is open, "Use Your Data from iCloud?" asks once. Use iCloud Data deletes what you entered in the welcome, puts the units back, and leaves the other device's data as it was; it can't be undone. Continue Setup keeps what you enter, which then replaces the other device's profile and goals. Quit with the welcome half done, and it opens again at the next launch, still able to ask.
- **How it knows the download is finished.** Apple gives no signal for that. HealthTracker lists the names and types of the records in your private iCloud database (read-only, never their values) every few seconds, and compares how many there are of each type with what is on the device. The check ends once nothing is missing and iCloud's list hasn't changed for 10 seconds. If some record never arrives (one that can't be decrypted, say), or iCloud refuses to list them, the check still ends once some of your data is here, an import has succeeded, none is running, and nothing has changed for 10 minutes while iCloud kept answering. Data another device hasn't uploaded yet can't be seen, so it can still arrive later. The rules are HealthCore's `ICloudDownload`.
- **Showing it again.** Settings > About > Show Welcome and Tips Again, or Help > Show Welcome and Tips Again on the Mac and in the iPad menu bar, turns tips back on, shows every tip again, and opens the whole welcome, without checking iCloud. On the Mac, when you use it from Settings, the welcome opens when you go back to the main window.
- **Kept on the device.** Whether you've seen the welcome and the tips setting aren't synced or in HealthTracker's own backups, so each device decides about its own welcome once.

### What's New

The first time HealthTracker opens after an update, a What's New sheet lists what changed in every release since the last one you opened on that device, as New, Improved and Fixed. It shows once, and only when there is something to show: not to new users, who get the welcome instead, and not after a release that only changed CI or tests. An update from a version without What's New shows only the new version's notes. To read every release's notes, use Settings > About > What's New, or Help > What's New in HealthTracker on the Mac. Which notes you've seen is kept on the device, like the welcome.

The notes are `CHANGELOG.md`, which release-please writes from the commit subjects and the app carries as a resource, so there is nothing else to maintain and no network access. HealthCore's `Changelog` drops the links and the entries whose scope people don't see (`ci`, `test`, `mac-vm` and others in `hiddenScopes`), and shows the scope as the part of the app. To reword a note after its PR was merged, edit that PR's description to add release-please's override, which it reads the next time it updates the release PR:

```
BEGIN_COMMIT_OVERRIDE
feat(watch): log calories without choosing a food
END_COMMIT_OVERRIDE
```

### Apple Watch

A small companion app for watchOS 26 (Series 7 and later; it comes with the iPhone app). Swipe up and down between three screens:

- **Today:** with a calorie goal, a ring gauge with what's left in its centre ("820 left", or "120 over" past the goal, when the ring is full and orange rather than green), in the iPhone's energy unit. The ring is measured as the complication's is (eaten against the day's allowance). One line below it reads "1,180 eaten of 2,000 kcal" (or "kJ"), eaten of the daily goal. Without a goal there is no ring: calories eaten, and a line saying to set a calorie goal on the iPhone. Below, today's meals in time order, each with its time, energy and foods (up to 30 foods across the day; a longer meal ends with "and N more"). Read-only: edit meals on the iPhone. Before the iPhone has sent anything, every screen says "Waiting for Your iPhone" ("Open HealthTracker on your iPhone to send your calories and foods to your watch."). Each morning, until the iPhone sends today's numbers, Today says "Waiting for Today's Calories" ("Open HealthTracker on your iPhone to update them. You can still log food and weight."); Log and Weight keep working meanwhile.
- **Log:** a Log Food button, a Quick Calories button, and what became of the last food or quick calories you logged. Log Food opens a picker listing the iPhone's favourite foods, then its recent ones (up to 20), with a search field above them. Search looks through your own foods and recipes on the iPhone (not the bundled reference foods), recently logged first; when the iPhone isn't nearby, it filters the listed foods instead and says so. One tap logs the food, with the amount shown (the amount you logged last time, in the unit you used), into the current meal, as Siri would, and closes the picker. Foods you've never logged, or whose last amount no longer fits the label, aren't listed or found. Quick Calories opens a number pad: type the energy of one serving, in the iPhone's energy unit, and tap Log. It goes into the current meal as the iPhone's Quick Calories form would log it with no name ("Quick Calories"), with no food created; name it or add protein, carbohydrate and fat on the iPhone afterwards. Below the pad, − and + set more than one serving (whole servings, up to 100), with the total under them. The pad takes whole numbers below 10,000 kcal a serving, the form's own limit. Under the last food or quick calories you logged, an Undo button appears once the log shows a check or "Sent, will log when your iPhone is nearby". It's offered only for that last log, until you log something else, the watch app is relaunched or the day changes. Undo asks the iPhone to delete what that tap logged (and the meal, if that leaves it empty), even if you've since edited or moved it on the iPhone; the watch then says "Deleted", or "Sent, will delete when your iPhone is nearby" if the iPhone is out of reach. If the iPhone can't do it (for example the log is older than the last 100 requests it remembers), the watch says "Couldn't undo this. Delete it on your iPhone."
- **Weight:** turn the Digital Crown to set a weight in the iPhone's unit, in steps of 0.1, starting at your last weight, then tap Log to save it now. VoiceOver can adjust it with swipes. Below, your latest weight and when it was taken ("Last: 72.4 kg · Today 7:42"). If you entered it in HealthTracker (on the iPhone, Mac or watch), Edit opens its own crown picker, starting at that weight, and Save changes its value on the iPhone; the time and note stay, and Apple Health gets the new value. A weight from Apple Health says so and can't be edited, and a weight still waiting for the iPhone can't be edited until the iPhone has logged it. Older weights aren't listed. With a weight goal set, a line below shows the progress, worded as on the iPhone ("Trend 79.6 kg · 2.4 kg to go · by Mar 12" or "Goal Reached · Trend 75.2 kg"); with no goal there is no line.

Complications: one Calories complication, in circular, rectangular, inline and corner styles. It shows what's left of today's goal ("820 kcal left", or "120 kcal over" past the goal), in the iPhone's energy unit. The ring measures what you've eaten against the day's allowance (eaten plus what's left, so Active Energy counts when the iPhone adds it), so it is full only when you're over. With no goal it shows calories eaten instead. With no readable snapshot it shows "—" (the rectangular style says "Open HealthTracker on your iPhone"). Tapping it opens the watch app on Today. Unlike the Today screen, after midnight it keeps the previous day's numbers until the iPhone sends new ones. The iPhone pushes an update whenever the figures change, within watchOS's daily budget for complication updates (about 50); once that's used up, the complication catches up when the watch app next receives a snapshot.

The watch keeps no data. The iPhone sends it a snapshot over WatchConnectivity, and every log and every undo is written by the iPhone, so Apple Health sync, Spotlight and backups treat it like any other entry. With the iPhone nearby, a tap shows a check once the iPhone has logged it; otherwise the watch says "Sent, will log when your iPhone is nearby", and the iPhone logs it, at the time you tapped, when iOS next lets the app run; the next snapshot then turns the message into a check or says why it wasn't logged. A request sent twice logs once. The iPhone still logs a request from the watch app's previous version, so a log made just before an update isn't lost. Logs and undos from the watch don't join a window's undo history, like Siri's. No new foods or editing foods on the watch, and no iPad or Mac pairing.

## Where things run

| Where | What runs | Status |
| --- | --- | --- |
| Linux VM | `swift test` for HealthCore | Verified locally |
| GitHub Actions | HealthCore tests on Linux; HealthStore, HealthSync and LabelScanning tests, the app's unit tests and a UI smoke test on macOS and an iOS Simulator | Runs on every push and PR at https://github.com/deviantintegral/healthtracker/actions |
| Mac | Generate the project, open it in Xcode, run the app | Not yet tried |
| Mac VMs (UTM), optional | The Apple-only package tests and the app's tests on macOS and the iOS Simulator, driven from the Linux VM before pushing (`scripts/mac-vm/run.sh`, see [docs/mac-vm.md](docs/mac-vm.md)) | `utm-mac-1` and `utm-mac-2` set up; all suites pass there |

Nothing that imports SwiftUI or other Apple frameworks can be built on Linux. App and UI code can only be checked by CI, on a Mac, or on a Mac VM.

## Linux setup

1. Install Swift with swiftly: https://www.swift.org/install/linux/. The package was developed with Swift 6.4.3 (swift-tools-version 6.0).
2. Run the tests:

   ```sh
   cd Packages/HealthCore
   swift test
   ```

The tests use Swift Testing.

## Mac setup

1. Install Xcode 27.
2. Install XcodeGen: `brew install xcodegen`.
3. From the repo root, run `xcodegen generate`. This creates `HealthTracker.xcodeproj` from `project.yml`.
4. Open `HealthTracker.xcodeproj`, choose the `HealthTracker` scheme, pick an iOS Simulator or "My Mac", and run.

Re-run `xcodegen generate` after changing `project.yml` or adding or removing source files. The generated project is not committed.

Debug builds show the commit hash after the version (`0.1.0 (abc1234)`, with `-dirty` for uncommitted changes) in Settings > About and the Mac's About window. TestFlight and release builds show the build number there instead (`0.1.0 (202612221930)`). The Mac VMs and CI builds get it through `HEALTHTRACKER_GIT_COMMIT`.

### Running on your own iPhone

A Debug build from Xcode is named "HealthTracker Dev" and has its own bundle IDs (`ca.furrypaws.healthtracker.app.dev` for the app), so it installs next to the [TestFlight](#testflight) app, with separate data. To install it on your own device:

1. In Xcode, select the `HealthTracker` target, then Signing & Capabilities.
2. Sign in with your Apple ID and set Team to your team. A free "Personal Team" works.
3. Connect the iPhone and run.

To put the Apple Watch app on a paired watch, select the `HealthTrackerWatch` and `HealthTrackerWatchWidgets` (its complications) targets too and set the same team, then run the `HealthTracker` scheme on the iPhone: the watch app is embedded in it and installs from the Watch app on the iPhone (My Watch, Available Apps) if it doesn't install by itself. This hasn't been tried on a device yet.

The watch app and its complications share an App Group, `group.ca.furrypaws.healthtracker.watch`, to pass the latest snapshot (Debug builds use `group.ca.furrypaws.healthtracker.app.dev.watch`). It is the `HEALTHTRACKER_WATCH_APP_GROUP` setting in `Config/HealthTrackerWatch.xcconfig`. If you change the bundle IDs for your own team, set it to a group of your own in `Config/Local.xcconfig` (see `Config/Local.xcconfig.example`) and run `xcodegen generate`. Whether a free Personal Team can sign an App Group on a device hasn't been checked.

Builds signed by a Personal Team expire after 7 days and must be reinstalled. You may need to change the bundle ID (Debug: `ca.furrypaws.healthtracker.app.dev`, in `project.yml`) if Xcode reports it is unavailable. Regenerating the project resets signing settings.

## TestFlight

`.github/workflows/testflight.yml` uploads the iPhone app (with the Apple Watch app) and the Mac app to TestFlight for internal testers, when release-please tags a release or when started by hand on `main`. Each run waits for approval in the `testflight` environment. [docs/testflight.md](docs/testflight.md) lists the one-time setup in order.

## Storage and sync

Data is stored with SwiftData. `HealthStoreContainer.make(_:)` builds the container for one of three configurations:

- `.inMemory`: nothing on disk. Used by UI tests (the app is launched with `-ui-testing`) and previews.
- `.local()`: an on-disk store in Application Support (inside the sandbox on macOS), with CloudKit off. The default build uses this.
- `.cloudKit(containerIdentifier:)`: the same store, mirrored to the user's private iCloud database in `iCloud.ca.furrypaws.healthtracker`.

The schema is versioned (`SchemaV17`, migrated from `SchemaV2` through `SchemaV16` in `HealthStoreMigrationPlan`). The data model below is described in [Data model](#data-model).

### Turning on iCloud sync

iCloud sync needs a paid Apple Developer Program account, so it is off by default and in CI. It is a build setting, not an in-app switch. TestFlight builds turn it on themselves (see [TestFlight](#testflight)). For your own builds, once enrolled:

1. Copy `Config/Local.xcconfig.example` to `Config/Local.xcconfig` (it is not committed).
2. Set `HEALTHTRACKER_CLOUDKIT = YES` and `DEVELOPMENT_TEAM` to your team ID.
3. Run `xcodegen generate` and build. The flag switches `CODE_SIGN_ENTITLEMENTS` to `HealthTracker/HealthTracker-CloudKit-iOS.entitlements` or `-macOS.entitlements` (iCloud, the container, iCloud key-value storage for settings and push notifications; the iOS file also declares HealthKit) and adds the `HEALTHTRACKER_CLOUDKIT` compilation condition, which makes the app use the CloudKit store. No source edits are needed.
4. In Xcode, check that the team owns the `iCloud.ca.furrypaws.healthtracker` container.

SwiftData creates the CloudKit schema in the Development environment as records sync. To create all of it at once, run a Debug build with the flag on and the launch argument `-initialize-cloudkit-schema`. Before a release, check in CloudKit Console that every field is encrypted, then deploy the schema to Production, following step 9 of [docs/testflight.md](docs/testflight.md#9-deploy-the-cloudkit-schema-to-production). Once it is deployed, schema changes must be additive.

Sync follows the system iCloud account. If the user is signed out, the app keeps working locally. See [iCloud sync status](#icloud-sync-status) for what Settings shows.

On iOS the default build uses `HealthTracker/HealthTracker-HealthKit-iOS.entitlements` (HealthKit and its background delivery, which Apple lists as available to free personal teams). The macOS build has no entitlements file and no HealthKit entitlement. Its macOS App Sandbox, outgoing network and user-selected read-only file access come from build settings (`ENABLE_APP_SANDBOX` and related) in `Config/HealthTracker.xcconfig`.

### iCloud sync status

Settings > Backup & Restore starts with **iCloud Sync**: a status with a line of explanation, and Last Upload and Last Download, the times of this device's last successful export and import. A problem adds **Copy Details**, which copies the technical errors for a bug report. Builds without iCloud show "Off". It describes this device only: Apple's API reports neither how many changes are waiting nor whether another device has them, and it has no way to start a sync, so the app offers none of these.

| Status | When |
| --- | --- |
| Last sync completed | A download finished since the app started, this device has uploaded, no failure is unresolved, and nothing was saved here after the last upload began. More data may still arrive: a first sync comes in parts, over several minutes. |
| Syncing… | A setup, upload or download is running. |
| Waiting for first sync | No upload, no download, or neither has ever finished on this device. |
| Waiting for iCloud | Changes haven't been uploaded yet, nothing has been downloaded since the app started, or iCloud was busy or unreachable. It goes on by itself. |
| Offline | The last upload, download or setup failed for lack of an internet connection. |
| Not signed in to iCloud, iCloud not available, iCloud needs attention | CloudKit's account status. |
| Sync problem | A setup, upload or download failed for a reason that won't pass by itself. It stays until a later one of the same kind succeeds. |

- `ICloudSyncMonitor` (in the app) listens to `NSPersistentCloudKitContainer`'s events, the account status and the app's own saves, from before the model container is created. `ICloudEvents` reads the events and the account.
- The rules are HealthCore's (`ICloudSync/`): `ICloudSyncTracker` (the status, with events in any order), `ICloudSyncFailure` (the cause inside a partial failure, and what is safe to copy) and `ICloudSyncText` (the wording).
- The times and the last problem are kept in `UserDefaults` on the device. They are never synced or in a backup.
- The copied details hold error domains, codes, messages, request IDs, the container, the account's status, and the app and system versions. Quoted text, record names, numbers, paths and addresses in messages are left out, and so is every message that doesn't come from CloudKit or Core Data's sync.
- UI tests script a state with `-icloud-sync <state>` (`completed`, `syncing`, `first-sync`, `waiting`, `offline`, `not-signed-in`, `storage-full`, `not-accepted`; the default is `off`), or switch a running app with a Darwin notification.

### Encryption in iCloud

Every synced value (foods, meals, weights, goals, the profile, Active Energy and scans) is stored in CloudKit's encrypted fields. The keys are in the user's iCloud Keychain, so only their own devices can read the values. Photos and other large values are CloudKit assets, which are always encrypted. The store on the device is unchanged.

- **What stays readable** to Apple: the record types and names, which records are related, and CloudKit's own created and modified times.
- **New attributes** must be encrypted from the start, with `@Attribute(.allowsCloudEncryption)`. CloudKit can't encrypt a field that already exists, and a field's encryption can't change once it is in Production. HealthStore's `CloudEncryptionTests` fails if a synced attribute isn't encrypted.
- **If the user resets their iCloud Keychain**, the copy in iCloud can no longer be read. The data on each device is not affected. SwiftData is expected to upload it again, but this hasn't been tested yet.
- **Open question:** App Review Guideline 5.1.3(ii) says apps may not store personal health information in iCloud. Apple hasn't said whether encrypted fields satisfy it. Settle this with Apple before any external TestFlight or App Store submission.

### Two-device sync checklist

The CloudKit path is not verified until someone runs this check. Use two devices signed in to the same Apple ID, both running a Debug build with the flag on:

1. On device A, open Foods and add a food with a name, energy and at least two other nutrients (for example protein and sodium).
2. Bring the app to the foreground on device B. Within a minute or so the food appears in Foods with the same nutrient values.
3. On device B, open Log and use Add Food in one of today's empty meals to log one serving of that food (the meal is saved with it).
4. On device A, the meal and entry appear in Log, and Today's remaining calories match device B.
5. On device A, delete the meal. On device B it disappears; the food stays in Foods.
6. On a Mac, log an entry, then choose Edit > Undo. The entry goes away.
7. On device A, restore a backup (Settings > Backup & Restore > Restore). Device B ends up with the same foods, meals and weights as device A.
8. With Apple Health connected on the iPhone, restore an older backup on the Mac. On the iPhone, weights from Health and past days of Active Energy are unchanged.
9. On device A, star a food in Foods. On device B it shows the star and appears under Favourites in Add Food.
10. On device A, build a recipe from two foods, and a second recipe that contains the first. On device B both arrive intact: the same ingredients, amounts and nutrition per serving, and the outer recipe still lists the inner one. Edit an ingredient food on device A; on device B both recipes show the recalculated values. Add a photo and a rating to a recipe on device A; on device B, Foods shows both, and the recipe editor shows them too. Save a food from a scan on device A; on device B, Show Photos opens both its front and its nutrition panel photos.
11. On device A, copy a reference food (Add to My Foods, or log it). On device B the same Food appears in Foods, and using that reference food there reuses it instead of adding a second copy.
12. On device A, change Settings > Units > Energy to kJ. Bring the app to the foreground on device B. It shows energy in kJ, and its Settings shows Kilojoules.
13. In CloudKit Console (Development), open a record type such as `CD_Food`. Every value field has an encrypted type; step 9 of [docs/testflight.md](docs/testflight.md#9-deploy-the-cloudkit-schema-to-production) lists the fields that don't.
14. After setting up an iPhone (connect Apple Health in the welcome, then check the Profile), install on a Mac that has never run HealthTracker and open it. "Syncing with iCloud…" shows with "This can take a minute.", then the app, with no welcome, and Settings > My Goals > Profile matches the iPhone.
15. Do the same on an iPad. After the check, only the Apple Health page shows; after connecting it, the app opens.
16. Repeat step 14 with a long history on the iPhone. The check stays up until all of it is on the Mac, however long that takes. "This can take a minute." gives way to the line about the first sync after a minute. Turn Wi-Fi off during it: the line says you're offline. Quit and reopen: the check comes back.
17. Repeat step 14, but choose Set Up Now at once and type a height and a unit that differ from the iPhone's. When the offer appears, choose Use iCloud Data. The Mac and the iPhone both show the iPhone's profile, goals and units.
18. On a device signed in to an iCloud account that has never had HealthTracker, the first launch opens the full welcome after a few seconds.
19. Open Settings > Backup & Restore on each device. iCloud Sync says "Last sync completed" with a recent Last Upload and Last Download. Log a food: it changes to "Waiting for iCloud" or "Syncing…", then back, with a new Last Upload.
20. Turn on Airplane Mode and log a food. iCloud Sync says "Offline" or "Waiting for iCloud", not "Last sync completed" or "Sync problem", and recovers once online. Sign out of iCloud: it says "Not signed in to iCloud".

## Data model

Models live in `Packages/HealthStore` (`SchemaV17`). Nutrition maths lives in `Packages/HealthCore` and is tested on Linux.

- `Food`: a reusable library item. Stores its label basis (per serving, per 100 g or per 100 mL), named serving sizes and nutrient amounts, plus a photo of the product front (`thumbnailData`, 1024 px) and, when a scan saved or corrected it, a photo of the nutrition panel (`panelPhotoData`, a CloudKit asset), whether it is a favourite, and the reference food it was copied from (`referenceID`, such as `cnf:1696`). Nutrients come from the `Nutrient` catalogue in HealthCore (energy plus the Canadian/US label nutrients).
- Recipes: a recipe is a `Food` with a servings count, an optional cooked weight, an optional method (plain text) and source link, and ordered `RecipeIngredient` rows (a food and an amount, plus a snapshot of that food's name and label). Its per-serving nutrition is derived from the ingredients by HealthCore's `RecipeCalculator` and stored in the Food's ordinary label fields as a one-serving label (with a gram weight when the cooked weight is known), so search, logging, snapshots and Health writing treat it like any other food. Nutrients that some ingredients don't state are kept as partial sums and listed on the Food as incomplete; a logged entry copies that list, so Today flags them. Recipes can contain recipes. HealthCore's `RecipeGraph` refuses loops and orders recalculation so inner recipes come first; a loop created by two devices editing at once is reported, not followed. A recipe can have a photo (in the Food's thumbnail) and a rating (`rating`, 1 to 5 stars or none; HealthCore's `RecipeRating` holds the range). Write recipes, their photos and ratings included, and save or delete any food, only through `RecipeStore`, which recalculates the recipes that contain it. A deleted ingredient's row stays, with its snapshot, so its recipes keep their nutrition.
- `Meal`: a time-stamped group of entries with a type (breakfast, lunch, dinner or snack, defaulted from the hour) and the time zone it was logged in. Deleting a meal deletes its entries.
- `FoodEntry`: one logged amount (servings, grams or millilitres) of a food. It stores a snapshot of the food's name and nutrients at the time it was logged, so editing or deleting the food later doesn't change history. Deleting a food leaves its entries in place.
- `WeightEntry`: body weight in kilograms. Its origin is the app or Apple Health (with the Health source name and sample UUID).
- `CalorieGoal`: a daily goal in kcal with the day it takes effect. The goal for a day is the latest one effective on or before it. Setting a goal twice on the same day updates it.
- `WeightGoal`: the goal weight (kg) and an optional target date. There is one; setting it again updates it, and `WeightGoal.clear` removes it. It stores no progress, projection or recommendation: those are computed (see [Weight goal](#weight-goal)).
- `UserProfile`: birth date, biological sex and height (cm), used only to estimate maintenance calories. Entered in Settings > My Goals > Profile or filled from Apple Health, and updated through `UserProfile.update`.
- `DailyActivity`: active energy for a day, imported from Apple Health. Write it only with `DailyActivityStore.upsert`, which also merges duplicates that sync can create.
- `PendingScan`: label photos waiting to be read or reviewed, from Foods' Scan Food (see [Barcodes](#barcodes) and [Label scanning](#label-scanning)): the device that runs it, the barcode (none when it was skipped, unless the photos show one), the food it checks (for a correction) and the result. Reviewing or dismissing it deletes it and its photos. Foods also keep the `barcode` they were found by.

- `RestaurantMenu`: a restaurant's menu, imported by the user: its name, its items with their stated nutrition (one JSON value, a CloudKit asset) and where and when they were last imported. Write it only through `RestaurantMenuStore`. A food copied from a menu keeps the item's ID (`menuItemID`) and isn't otherwise linked, so changing or deleting a menu never changes foods.
- `PendingHealthDeletion`: a synced tombstone left when an app weight or food entry is deleted, so whichever iPhone or iPad syncs next deletes its Health samples.
- `HealthSyncState`: HealthKit query anchors, the version this device last wrote to Health for each record (keyed by sync identifier), the connected flag, the last sync time, the dietary types this device has been allowed to write, food samples it may have left in Health while one of them was turned off, and the Health weight samples this device imported (kept beside the anchors). It is device-local: it lives in its own `SyncState` configuration that never mirrors to iCloud.

`WeightEntry` and `FoodEntry` also carry a stable `syncID` and a Health sync version for [Health integration](#health-integration).

Daily totals are never stored. `DaySummary.load(day:in:)` computes them from the day's entries each time, and marks a nutrient total incomplete when some entries don't record it.

Remaining calories = goal − eaten + active energy. With no goal, Calories Remaining shows "No goal" and the Daily Goal row has Set a Goal, which opens Settings > My Goals; with a goal, the row itself opens it (on iPhone a tap; on the Mac a double-click or Return, and on Mac and iPad the inspector's Change Goal). The Daily Goal field there shows today's goal and saves when you finish editing it (leave the field, close Settings, or press Return on the Mac); there's no Save button, and an empty or unchanged value saves nothing. Today shows Calories Remaining (or Calories Over, once you pass the goal) and Active Energy at the top in large type, with a bar under Calories Remaining of the food eaten against the day's budget (the goal plus Active Energy; full once over, in one colour), then the Calories section, which reads as a sum: Daily Goal, Food (−), Active Energy (+, when there is activity data) and Remaining or Over (when there is a goal). Trends' day details show the same section. Then today's log, then the day's Nutrients. The log is the Log's own view of today, with the same editing: Add Food in a meal (an empty meal is saved with its first food), Edit Amount, Edit Meal, New Meal, Log Again, Save as Recipe, Copy, Cut and Paste, delete, and undo; on the Mac and iPad the inspector edits the selected food or meal, and Edit > Cut, Copy and Paste and the Food menu work there too. The Log tab is unchanged and still edits any day. A goal set with Use This Goal says "From your weight goal" under Daily Goal, and under its date in Goal History; the app records how each goal was set rather than comparing numbers, so a goal you type never gets the line.

Display units are preferences in `UserDefaults` (`PreferenceKey`): body weight in kg or lb, energy in kcal or kJ. Storage is always kg and kcal. Defaults follow the locale (lb in the US, kJ in Australia and New Zealand).

With iCloud sync on, the two units sync between devices through iCloud key-value storage (`NSUbiquitousKeyValueStore`). `PreferenceMirror` copies a change in `UserDefaults` up to iCloud and a change from iCloud down to `UserDefaults`, and the screens update on their own. HealthCore's `PreferenceSyncRule` decides which value wins: at launch, after iCloud's first download and after an iCloud account change, a unit already in iCloud wins and a device's explicit choice is uploaded when iCloud has none. A locale default is never uploaded. Later changes are last-writer-wins. Reminder settings stay on each device. Free builds have no iCloud, so their units stay per device.

### Trends

The Trends section charts weight, calories and macros with Swift Charts. Nothing is stored for it: `TrendLoader` (HealthStore) reads the records and `TrendReport` (HealthCore, tested on Linux) computes every number.

- **Ranges**: Week (7 days) and Month (the last 30 days) are drawn per day. 6 Months (26 weeks) and Year (52 weeks) are drawn as weekly averages, with weeks starting on the locale's first weekday; the last week is the current, partial one. All covers your whole history: while that fits in Year it draws exactly what Year does, and past that it draws monthly averages by calendar month, from the month of your first weigh-in or logged food to the current, partial month. Every range ends today. Each window keeps its own range.
- **Calories**: eaten energy against the day's budget, which is the goal in effect plus that day's Active Energy (0 when there is none), as in Today's remaining calories. The goal is drawn as a dashed reference line.
- **Macros**: protein, carbohydrate and fat in grams, and each one's average share of calories at 4, 4 and 9 kcal per gram. Shares are of the three macros' combined energy, so they add up to 100%.
- **Weight trend**: weigh-ins are averaged per day, then smoothed with a time-weighted exponential moving average (factor 0.1 per day: after a gap of *d* days the new day's weight is 1 − 0.9^*d*). It is computed over all history, so a range starts at the true trend. Weights record no time zone, so they are assigned to days in the device's current time zone.
- **Gaps and today**: days with nothing logged are gaps, never zeros, and are left out of averages. So are days whose entries list no energy: their calories are unknown, not 0. Today is drawn but left out of averages, macro shares and the on-budget count until it is over; in the weekly ranges this holds on the first day of the week too, when the current week holds only today (and likewise for All's current month). The weight trend includes today's weigh-ins, and counts a Health sample once even when sync briefly duplicates it. When today is the only day logged in a range drawn as averages, the Calories and Macros cards give way to one that says so and offers Show Week.

Hover (Mac) or tap (iOS) a chart to read a day's, week's or month's values. On the Mac and on iPad in regular width, clicking or tapping a chart also shows that day's calories, nutrients and weight (as Today shows them) or that week's or month's averages in the inspector, which otherwise shows the latest day, week or month; its Previous and Next buttons, and View > Previous Day and Next Day (⌘[ and ⌘], Previous Week and Next Week on 6 Months and Year, Previous Month and Next Month when All draws months), step through the range, and Go to Today (⇧⌘T) returns to the latest.

## Backup and export

All data lives on one device until iCloud sync is on, so HealthTracker can save it to files you keep. Nothing goes to a server.

- **Format.** Backups are format version 3, which added saved restaurant menus. Earlier backups still restore, and an app from before version 3 refuses a newer one. Menus aren't in the CSV export.
- **Export Backup…** (File menu, ⇧⌘E on the Mac; Settings > Backup & Restore on iPhone and iPad) saves everything to one file, `HealthTracker Backup <date>.htbackup`, wherever the system save panel reaches: Files, iCloud Drive or a Mac folder. It holds every food (with its barcode), meal, food entry, weight, calorie goal, weight goal, profile, day of Active Energy, saved restaurant menu and scan waiting in To Review (with its photos), including Health sync identifiers. A `.htbackup` is a zip archive: rename it to `.zip` and any unzip tool opens it (double-clicking opens HealthTracker instead). Display units and Health sync state are device settings and stay out. The format is open and documented in [docs/backup-format.md](docs/backup-format.md).
- **Export as CSV…** (⌥⇧⌘E; Settings > Backup & Restore) asks for a folder and saves two spreadsheet files into it: the food log (one row per entry, nutrients in kcal, g, mg and µg) and weights (kg). Scan photos are never in CSV. An existing file is never replaced; a number is added instead. CSV is export-only.
- **Restore from Backup…** (File menu, deliberately without a shortcut; Settings > Backup & Restore) opens a backup, shows what it holds, and after confirmation **replaces the app's data** with it: foods, meals, calorie goals, saved restaurant menus and the weights entered in HealthTracker. It reads backups from this and older app versions, including earlier `.json` backups, and refuses a file from a newer format version with a message to update. Records missing a required field are skipped, and the confirmation says how many (`docs/backup-format.md`). Opening a `.htbackup` from Finder or Files also shows the restore confirmation, and restores nothing until you confirm. A file that can't be read, is damaged or isn't a backup gets a message with **Choose Another File…**, which opens the file panel again (a shared recipe file that can't be used gets the same in Foods). On iPhone and iPad the opened copy is deleted afterwards.
- **Before every restore**, the current data is saved as a dated safety copy (`Safety Backup <date>.htbackup`) in the app's own storage. Older `.json` copies stay listed. The newest five are kept. If saving fails, nothing is restored. **Restore Previous Data** (File menu, and the Undo Last Restore row of Settings > Backup & Restore) offers those copies, newest first, so a restore can be reversed, even after restoring twice. It takes a safety copy of its own first. Edit > Undo can't reverse a restore.
- **Apple Health**: Health's data survives a restore on any device, including a Mac restore that reaches the iPhone through iCloud. Weights imported from Health and days of Active Energy already on the device stay as they are; the backup only adds Active Energy for days the device lacks, and never restores Health-origin weights. Restored weights and food entries keep their sync identifiers, so Health replaces their samples instead of gaining copies, and app records the restore removed are deleted from Health at the next sync. The restoring device's next sync re-reads Active Energy from the start. Query anchors are kept, so deletions Health reports later still apply.
- **iCloud**: with iCloud sync on, a restore replaces the data on every device signed in to the account. The confirmation says so.
- **Fresh Start…** (File menu, deliberately without a shortcut; the last row of Settings > Backup & Restore, above Developer in Debug builds) empties the app after confirmation: every food, recipe, saved restaurant menu, meal, food entry, weight entered in the app, calorie goal and day of Active Energy. It takes a safety copy first, as a restore does, so **Restore Previous Data** brings everything back, Active Energy included; if the copy can't be saved, nothing is erased. Weights imported from Apple Health, display units and other settings, and the Health connection stay. The device's next Health sync reads Active Energy again. With iCloud sync on, the data is erased on every device, and the confirmation says so; an iPhone that didn't run Fresh Start itself re-reads only recent days of Active Energy (unverified, as CloudKit is off in every build).
  - **Apple Health is untouched by default.** On iPhone and iPad with Health connected, the confirmation offers **Also remove from Apple Health**, off each time. Off, the weights and food HealthTracker wrote stay in Health as ordinary samples; later syncs neither delete them nor import them back, and you can delete them in the Health app. On, they're removed at the next sync, as an ordinary delete is, and Restore Previous Data writes them back. The Mac has no Health store and doesn't offer the option.
  - Code: `BackupService.freshStart(removingHealthSamples:)`, built on `BackupRestorer.eraseAll`, which shares the restore's removal. Sample data (below) uses it with Health kept.
- **Sample data for demos** (Debug builds without iCloud only; Settings > Backup & Restore > Developer > Sample Data > **Fill…**, the last section of Backup & Restore) replaces all data with about seven months of generated meals, weigh-ins, calorie goals and Active Energy, relative to today. It's the same data as the Trends UI tests' `-seed-trends` (`DemoData`). After a confirmation it first turns Apple Health sync off on this device (iPhone and iPad), so no sample meal or weight reaches Health; then runs Fresh Start with Health kept, which saves a safety copy and queues no Health deletions; then generates the data. Weights imported from Health stay. To go back: Fresh Start (so the sample Active Energy goes too), then Restore Previous Data with the copy from before the sample data, then Connect Apple Health. Reconnecting before that writes the sample meals and weights to Health. Release builds don't compile the option, and CloudKit builds leave it out, since sample data would reach every device on the account.

UI tests skip the system panels: `-ui-testing -ui-test-backups YES` makes export and restore use a temporary folder, and `-seed-sample-data YES` starts with three weeks of sample data. The real save and open panels are checked by hand.

## Health integration

On iPhone and iPad, HealthTracker syncs with Apple Health:

- **Active Energy** is read as daily totals into `DailyActivity`, so remaining calories include activity (for example from an Apple Watch).
- **Weight** syncs both ways. Weights logged in the app are written to Health. Weights from other sources (a smart scale, another app, manual entries in Health) are imported. Deleting an app weight in the app deletes its Health sample, and deleting it in Health deletes it from the app.
- **Food** is written one way. Each `FoodEntry` becomes a Health food correlation of dietary samples (energy plus every nutrient with a HealthKit type), with the food name and meal time. Editing an entry rewrites it, and deleting the entry or its meal deletes it. Food is never read back from Health.

Weights imported from another Health source are read-only in the app: no edit and no delete. HealthKit only lets an app delete samples it saved. The Weight screen shows their source ("From …"), and the entry leaves the app once Health reports the deletion.

Every sample the app writes carries a HealthKit sync identifier (from the record's `syncID`) and a version that goes up on each edit. Health uses them to replace edited samples and to collapse writes of the same record from several devices or retries.

The version last written to Health is kept in the device-local `HealthSyncState`, not on the record. Undo reverts a record's stored properties, so bookkeeping on the record would be reverted too and the undone value would never reach Health. Kept apart, an undone edit restores an older version than Health holds, and the engine rewrites it one above the written version (and moves the record to that version). Applying a deletion forgets the record's written version, so a deletion that is undone after it reached Health is written again as new.

### Devices

- **iPhone and iPad**: each device that connects syncs with its own Health store. The connection and query anchors are per device.
- **Mac**: macOS has no Health store, so the Mac app doesn't link HealthSync and declares no HealthKit entitlement. It sees imported weights and Active Energy, and its logged food and weights reach Health, only through iCloud, so only when `HEALTHTRACKER_CLOUDKIT` is on (see [Turning on iCloud sync](#turning-on-icloud-sync)). Settings > Apple Health on the Mac explains this.

Without iCloud, each iPhone or iPad has its own store. Sync identifiers still keep Health free of duplicates, but a deletion made on one device can't reach another device's store.

### Connecting and permissions

Nothing is asked at launch. The user connects from Settings > Apple Health, or from Today's "No activity data" state, and iOS shows its permission sheet. The app asks to read weight and Active Energy, and your date of birth, biological sex and height, read-only, to fill the Profile: when you connect in the welcome (empty fields only), and with Fill from Apple Health in Settings > My Goals > Profile. They are never written back, and not used for anything else. It asks to write weight and the dietary types in the nutrient catalogue. The usage strings are `NSHealthShareUsageDescription` and `NSHealthUpdateUsageDescription` in `HealthTracker/Info.plist`.

Settings > Apple Health shows each kind of data (weight, Active Energy, nutrition), the last sync time, first-sync progress and a Sync Now button. HealthKit doesn't tell apps whether reading is allowed, so Active Energy with no data shows "No data from Apple Health" rather than "denied", with a note under it: either nothing is recorded yet, or reading Active Energy is turned off, and where in the Health app to check. The pane's footer says how to stop syncing: turn off HealthTracker's access in the Health app. A type the user stops the app writing shows "Writing turned off in Health", and its writes are skipped.

HealthKit only lets an app delete or replace samples of types it may write. If a nutrient's write access is turned off after the app has written it, food deleted or edited meanwhile leaves that nutrient's old sample in Health. The device remembers these, and once access is back it deletes the stale samples and rewrites edited entries with their current values. If Health rejects the device's weight history position (its query anchor), the next sync reads every weight again and removes weights from other sources that were deleted in Health meanwhile. It removes only weights that device imported itself: with iCloud on, a weight another device imported may never have been in this device's Health store, and removing it would remove it everywhere. A weight imported before the device kept this record is never removed this way, unless a later sync reads it from that device's Health again. It doesn't remove any when no weights from other sources come back at all, which is what turning off weight reading looks like.

### When sync runs

`HealthSyncCoordinator` (`HealthTracker/Health/`, iOS only) runs the `HealthSyncEngine`:

- when the app becomes active;
- about two seconds after a save that touches weights, food entries or pending deletions;
- through HealthKit background delivery: weight immediately, Active Energy hourly. iOS throttles background work, so these runs are best effort.

The first sync imports all weight and Active Energy history and writes all existing food entries.

### Entitlements and accounts

The iOS app uses `HealthTracker/HealthTracker-HealthKit-iOS.entitlements` by default, or `HealthTracker-CloudKit-iOS.entitlements` when iCloud is on. Both declare `com.apple.developer.healthkit`, an empty `com.apple.developer.healthkit.access` and `com.apple.developer.healthkit.background-delivery`. `Config/HealthTracker.xcconfig` picks the file. There is no build flag for HealthKit: per Apple's documentation ("Supported capabilities (iOS)", checked 2026-12-03), HealthKit is available to free Apple Developer accounts (personal teams), and background delivery is part of that capability. This has not yet been confirmed by building to a device with a personal team. If provisioning fails, background delivery is the part to put behind a flag.

### Code

- `Packages/HealthCore/Sources/HealthCore/HealthSync/`: the sync decisions. `WeightReconciler`, `FoodReconciler` and `ActivityReconciler` are pure functions, tested on Linux.
- `Packages/HealthStore`: the sync fields added in `SchemaV3` and the helpers in `HealthSyncRecords.swift` that edit and delete synced records, bump versions and leave tombstones.
- `Packages/HealthSync`: the `HealthGateway` protocol, `HealthKitGateway` (the only code that imports HealthKit), `FakeHealthGateway` for tests and the `HealthSyncEngine` actor. Its tests run on macOS: `swift test --package-path Packages/HealthSync`.
- The app: `HealthSyncCoordinator` and Settings > Apple Health (`HealthTracker/Settings/HealthSettingsSection.swift`). UI tests launch with `-ui-testing YES -fake-health YES` to use the fake instead of HealthKit, and add `-fake-health-connect-delay <seconds>` to hold the fake in the connecting state, or `-fake-health-profile YES` to give it a birth date, sex and height. `-show-welcome YES -icloud-check arrives|none|waiting` scripts the welcome's check of iCloud.

CI builds unsigned for the iOS Simulator, so the HealthKit entitlement isn't applied there and real HealthKit can't run. The engine is tested against the fake gateway, and the rules in HealthCore.

### On-device checklist

Real HealthKit behaviour is **unverified**: this checklist has not been run yet. Use an iPhone with Health data and a build from [Running on your own iPhone](#running-on-your-own-iphone).

1. **Connect**: open Settings > Apple Health and tap Connect Apple Health. The permission sheet appears (and not before). Allow everything.
2. **Backfill**: after the first sync, Today shows today's Active Energy in remaining calories, and the Weight screen lists your Health weight history, each with its source.
3. **Weight, app to Health**: add a weight in the app. It appears in the Health app's Weight data, with HealthTracker as the source.
4. **Weight, Health to app**: add a weight in the Health app. Bring HealthTracker to the foreground; it appears on the Weight screen, read-only, with its source.
5. **App weight edit**: edit the app weight from step 3. Health shows the new value, with no duplicate sample.
6. **Rapid edits**: edit the same app weight twice in quick succession, then bring HealthTracker to the foreground to sync again. Health shows exactly one sample for it, with the latest value, and the weight is still in the app. HealthKit is expected to keep one sample per sync identifier, replacing it only on a higher sync version; `FakeHealthGateway` assumes a save at an equal or lower version is silently ignored rather than an error. Both are **unverified** on a device.
7. **App weight delete, in the app**: delete that weight in the app. It disappears from Health.
8. **App weight delete, in Health**: add another weight in the app, sync, then delete it in the Health app. It disappears from the app.
9. **Health-sourced weight delete**: delete the weight from step 4 (or a smart-scale weight) in the Health app. It disappears from the app. Confirm the app offers no edit or delete for such weights.
10. **Food write**: log a food with energy and some other nutrients. Health > Nutrition shows the energy and nutrients at the meal time.
11. **Food edit**: change the entry's amount, and move its meal to another time. Health shows the new values and time, with no duplicates.
12. **Food delete**: delete the entry, then a whole meal. Their nutrition data disappears from Health.
13. **Background updates**: with HealthTracker in the background, step on a smart scale or add a weight in Health, then wait. Open HealthTracker: the weight is already there. Check that Active Energy for today updates within a few hours without opening the app.
14. **Partial permission**: in the Health app, turn off HealthTracker's write access for weight. Settings > Apple Health shows weight as "Writing turned off in Health", and logging a weight still works in the app.
15. **Nutrient turned off and back on**: log a food with energy and protein and sync. In the Health app, turn off HealthTracker's write access for protein, then delete the food in the app and sync. The energy disappears from Health and the protein stays. Turn protein back on and sync: the protein disappears too.
16. **Fresh Start, Health kept**: with some app weights and food in Health, run Settings > Backup & Restore > Fresh Start with Also remove from Apple Health off. After a sync, HealthTracker is empty and Health still shows those weights and that nutrition, once each. Restore Previous Data brings them back to the app, with no duplicates in Health.
17. **Fresh Start, Health removed**: run Fresh Start again with the option on. After a sync, HealthTracker's weights and nutrition are gone from Health, and weights from other sources stay. Restore Previous Data writes them back to Health after the next sync.
18. **Across devices** (needs `HEALTHTRACKER_CLOUDKIT`): with the app on an iPad or Mac on the same iCloud account, Health weights and Active Energy from the iPhone appear there, and food logged there reaches Health once the iPhone syncs.

## Label scanning

A Food can be created from two photos, the product front and its Nutrition Facts panel, instead of typing the label in. Scan Food, which starts with the barcode, takes these photos when you choose No Barcode or the barcode isn't known: see [Barcodes](#barcodes).

How it works, on iPhone and on Apple silicon Macs:

1. Vision's document recognition reads the photos' text and the panel's table, on the device.
2. Apple's on-device Foundation Models model reads the photos plus that text and fills in a structured draft: the name a shopper would use (the product line, then the variety, so "Doritos Nacho Cheese" rather than "Nacho Cheese", using only words on the package), and the brand, label basis, serving sizes and nutrient rows as printed. You can edit the name and brand before saving. It first asks for structured output with the photos attached. If that fails, it transcribes the photos to text and then structures the text. Photos are scaled down or dropped until the prompt fits the model's context window. The model picks its most likely answer rather than sampling one (greedy sampling), so the same photos give the same draft with the same model, and when a label prints the name or brand in two languages it uses the app's language (English today).
3. HealthCore turns the rows into app values (English and French names, decimal commas, kJ to kcal, salt to sodium). It then compares them with the nutrient rows the panel's OCR text states clearly (one nutrient name, then its amount). Where such an amount is missing from the model's rows or differs, the text's amount is used and flagged. A value the text has no clear row for is kept, and flagged when the text confirms at least half of the model's other values. A row name with a missing or wrong first letter still counts when only one long nutrient name fits. Two amount columns give no clear row, and neither does a row under a nutrient ("Soluble Fiber", "Other Carbohydrate") or a number split at its thousands ("1 046 kJ"). Energy the text states only in kilojoules can confirm the model's Calories or fill them when they're missing, and never replaces them. Then it checks the values: energy against 4/4/9 kcal per gram of carbohydrate, protein and fat, parts larger than the nutrient they belong to, impossible amounts per 100 g, a missing serving weight, Calories that neither reading has, unrecognised rows, and fields the model wasn't sure about. It also flags words of the name or brand that neither photo's text has, allowing for OCR's misreadings (a letter off in a longer word, a word split in two or joined to its neighbours, Cyrillic or Greek lookalike letters). The name and brand are never changed.
4. The usual food form opens pre-filled, with suspect fields marked and the photos alongside. Each flag says why, such as a value taken from the label's text, one the text didn't confirm, or a name or brand word not found on the package. A section at the top, "3 values to check", lists them (the count is of distinct fields), and each row scrolls the form to its field. On iPhone, a Compare with Photos row opens the photos in Quick Look. Nothing is saved until you tap Save. Saving keeps the front photo (1024 px) and the nutrition panel photo on the food; the front shows in the Foods list. Tap a photo while reviewing to open it in Quick Look.

If Apple Intelligence is off, unsupported or still downloading, the form opens blank with the photos and the reason.

**Reading in the background.** From Foods (Scan Food, and on the Mac File > Scan Food…, dropping and pasting), Read Label doesn't wait for the reading. It stores the photos as a waiting scan and closes the sheet. The scan shows "Reading the label…" in To Review and is read in the background, one at a time, oldest first; open it there with Review Scan to get the form above, with Possible Duplicate. Foods clears a search or the favourites filter if it hides To Review, and scrolls to the new scan. With Apple Intelligence off, the scan is still queued and its photos wait. To scan another item, tap Scan Food again. Add Food in the Log reads right away and goes to the amount form, because it logs the food now; it has no Read Later.

In Add Food, Scan Food's photo step starts the work it can before you tap Read Label: the on-device model is loaded when the sheet opens, each photo's text is read as soon as it's added, and the prompt is sized once both photos are in. Read Label then waits only for what isn't finished. Replacing, removing or swapping a photo redoes just the work that depended on it, and closing the sheet stops it all. The model gets exactly the same prompt either way.

The on-device model also suggests names for recipes made from a meal ([Recipes](#recipes)): it gets only the foods' names, on the device, never over the network (not even in builds with Private Cloud Compute), and the name only pre-fills the recipe editor.

**Privacy.** With the default build, the photos are read on the device. The product front and the nutrition panel photos (1024 pixels on the longest side, JPEG, quality 0.8) are kept with the food, whether it was saved or corrected from a scan. New photos only: photos kept earlier are unchanged. They sync through iCloud like the rest of the food when iCloud sync is on. Photos taken in Add Food's Scan Food are dropped when the sheet closes. Photos taken in Foods' Scan Food are read in the background and are different: the front and panel photos (2048 pixels on the longest side, JPEG) are **stored, and synced through iCloud when sync is on**, until the scan is reviewed, so a scan taken on the iPhone can be reviewed on the Mac. Reviewing (Save, Use Existing, Update Existing, Apply) or dismissing the scan deletes them. They are in backups while they wait, and never in CSV. A food's kept photos are in backups too (`photos/food-<n>-panel.jpg` for the panel).

**Viewing photos.** Show Photo (or Show Photos, when a food has two) in the Foods list's context menu opens a food's, a recipe's or a waiting scan's photos in Quick Look, front first. On the Mac, File > Quick Look Photo (⌘Y) and Space do the same for the selection. Clicking or tapping the photo in the Foods inspector opens it too.

**Requirements.** A device that supports Apple Intelligence (for example any iPhone 16 or an Apple silicon Mac), with Apple Intelligence turned on. Accuracy is measured on five products only: see the evaluation below.

**The photo step.** On iPhone and iPad, once the front photo is set the step moves on to the panel by itself, showing the front in a Front row with Retake. Each step says which photo it wants, with Take Photo and Choose from Photos…; the camera opens only when you tap Take Photo. Before a scan is read without Apple Intelligence, the sheet says why and that the photos will wait in To Review.

**Where to scan from.** iOS: Scan Food in the Foods toolbar or in the Log's Add Food picker, then the camera or photo library for each shot. macOS: the same buttons, File > Scan Food… (⇧⌘O), dropping or pasting (⌘V) photos on the Foods list, or File > Import from iPhone or iPad (Continuity Camera). Dropped, pasted and imported photos are checked for a barcode first: a match is handled as at the barcode step in [Barcodes](#barcodes) (the photo that showed it isn't kept), and otherwise they fill the photo slots.

On the Mac, Scan Food's photo step has a Front slot and a Nutrition Panel slot, each with its own Choose File…, Choose from Photos… and Take Photo… buttons, so a photo always lands where you meant it to. A filled slot offers Replace and Remove. A file that isn't a readable photo shows a message in its slot. Photos dropped or pasted onto the sheet fill the empty slot; when two arrive together, the Mac guesses which is the panel, and Swap fixes a wrong guess.

**Mac cameras.** Take Photo… opens a live preview from the Mac's preferred camera and a menu of every camera it can see: the built-in FaceTime camera, USB webcams, and an iPhone used as a webcam with Continuity Camera (macOS picks a nearby iPhone first when it can). The photo is saved the right way round even if the preview is mirrored, and you can retake it before using it. The first time, macOS asks for camera access. If it's turned off, the camera sheet links to System Settings > Privacy & Security > Camera. Take Photo… is hidden when no camera is connected.

**Duplicate Foods.** If the scan looks like a food you already have (the same product scanned twice, or one you typed in), the review shows up to three of them under Possible Duplicate. Matching ignores case, accents and word order, doesn't mind a missing brand, and compares nutrition per 100 g or 100 ml. For each match you can:

- **Use Existing**: drop the scan and use that food. From the Log's Add Food picker, you go straight to the amount.
- **Update Existing**: replace that food's nutrition, serving sizes and photo with the scan's, after confirming. Its name, brand and notes stay, and past log entries don't change: each keeps the nutrition it was logged with. Recipes that use the food are recalculated. Recipes themselves are never offered as duplicates.
- **Save as New**: the form's Save, as before.

New Food in Foods looks for a food with the same name too, as you type: "You already have…" appears under Brand, and Show Food closes the form without saving and selects that food.

To combine duplicates you already have, select two or more foods and choose Merge Foods… (context menu everywhere, Edit mode's bottom bar on iPhone and iPad, Edit > Merge Foods… ⇧⌘M on the Mac). Pick the food to keep: every log entry of the others points to it (their logged nutrition doesn't change), its blank photo, brand and notes are filled from the others (and an unrated recipe takes another recipe's rating), it becomes a favourite if any of them was one, recipes that used the others use it instead (and are recalculated), and the others are removed. A merge that would make a recipe contain itself, such as keeping a recipe and merging one of its ingredients into it, is refused. Undo reverses the whole merge in one step. With iCloud sync, an entry another device logs to a merged-away food before it syncs keeps its logged nutrition but loses its link to a food; merge again if that matters.

**Private Cloud Compute.** Set `HEALTHTRACKER_PCC = YES` in `Config/Local.xcconfig` to also offer Apple's larger server model, which is tried before the on-device one. It needs Apple's managed PCC entitlement (and so a paid developer account), and sends the photos to Apple's servers. The flag adds the `HEALTHTRACKER_PCC` compilation condition and switches to an entitlements file with `com.apple.developer.private-cloud-compute`. That key name comes from Apple's developer forums, not Apple's documentation, and is unverified. Without the flag, the app contains no PCC code.

**Fixtures and the evaluation.** `LabelScanningEvaluation/Fixtures` holds real label photos with their expected values, and a recording of what OCR and the model returned for each, which HealthCore's tests replay. See its README for adding a product (crop, strip metadata, review before committing: the repository is public) and for running the evaluation on an Apple Intelligence Mac:

```sh
LABEL_SCANNING_EVALUATION=1 swift test --package-path Packages/LabelScanning --filter Evaluation
```

The report's runs show the wait after Read Label, the time before it and each stage's time (OCR, prompt budget, model, draft), and a table at the end averages them. The evaluation prepares each scan as Scan Food's photo step does and taps Read Label once the early work is done. In Instruments, the app's `LabelScanning` signposts (subsystem `ca.furrypaws.healthtracker`) mark the same stages.

CI runs the LabelScanning tests with a stubbed model (no Apple Intelligence on the runners), plus a check that no fixture has GPS metadata. UI tests launch with `-stub-label-scanner YES` to scan without a camera or model; adding `-stub-label-ocr-text YES` gives the stub sample OCR text, so the flags from the label's text show.

## Barcodes

Scan Food (Foods toolbar, the Log's Add Food picker, and on the Mac File > Scan Food… (⇧⌘O)) starts with the barcode, the fast path for packaged foods. If the product has no barcode or it won't read, **No Barcode** goes straight to the front and panel photos (see [Label scanning](#label-scanning)). The barcode is matched, in order, against:

1. **Your own foods.** A food that already has the barcode opens straight away (from Add Food, at its amount). Your edits always win over bundled data.
2. **The bundled barcode files**, the device region's own first:
   - **Canada:** `Barcodes-CA.bin` in `HealthCoreReferenceData` (about 1.7 MB, 27,461 products) holds every eligible product sold in Canada that anyone scanned on [Open Food Facts](https://world.openfoodfacts.org) (the rules are under "Regenerating the barcode files"). In the pinned snapshot, those products account for about 78% of scans of Canadian products. That is as high as the file can go under those rules: of the other 22% of scans, about 13% are of products without energy per 100 g and 7% of products with Open Food Facts data-quality errors, and the rest are duplicate rows, invalid or in-store barcodes and products without a name. Adding the unscanned products would add size but no measured scans.
   - **United States:** `Barcodes-US.bin` (about 21.6 MB, 423,079 products) holds every product in USDA [FoodData Central](https://fdc.nal.usda.gov/)'s Branded Foods with a valid UPC or EAN: one row per barcode, the most recently published. Measured against Open Food Facts' most-scanned US products, about 46% of them are in it, so about half of US scans hit; the rest go to step 3.

   Both files hold name, brand, serving and package size and nutrition per 100 g or 100 ml, and every device searches both. A device in the US searches the US file first, and every other region (Canada included) the Canadian file first. When both files have a barcode, the first file's product is used whole; values are never merged between files. A hit opens **Product Found**: editable Name and Brand, then the barcode (with **Edit Barcode…**) and its source, then the nutrition the data holds (energy, fat, carbohydrate and protein, with a dash for anything missing) per serving, per 100 g or per 100 ml, with the Serving and Package rows. Bundled names are often in capitals, so they are shown in ordinary capitals ("Peanut Butter", not "PEANUT BUTTER"); only the name changes, never a value, and you can edit it before saving. Save is off while the name is blank. If one of your foods looks like the product, **Already in Your Foods?** lists it under the name and brand, and **Use Existing** adds the barcode to that food instead of making a new one (undoable; the food keeps its own values, and takes the front photo only if it has none). Two photos are optional: **Front**, which is kept as the food's photo, and **Nutrition Panel**. **Save** adds the product as a food at once, and with a photo of the Nutrition Facts panel, **Save and Check Label** saves it and checks it. The panel is read in the background and compared with the saved values. A difference (or a new serving size) waits in To Review as "Label check: <food>". Opening it shows **Check Label**: the saved and scanned values side by side, with "Check the photo" on any change of more than 20 %, since a big change is more often a misread than a wrong entry. **Apply Scanned Label** updates, at once and undoably, the nutrients the scan read, takes the label's basis and adds its new serving sizes (logged entries keep their values, recipes are recalculated). **Keep Saved Values** drops the check and leaves the food as it is. A check whose label matches the saved values clears by itself when the scan is read, so nothing is left to review. Nutrients the scan didn't read are listed as kept and keep their saved values, converted to the label's basis (for example from per 100 g to per serving). When they can't be converted, because the label's serving has no weight or volume, Apply Scanned Label isn't offered. Open Food Facts values are entered by volunteers, and Branded Foods values by manufacturers, and either can be wrong or out of date; the panel check is how they get corrected.
3. **Neither.** Take the product front and panel photos and carry on (No Barcode goes here too). From Foods, the label is read in the background and the new food's draft waits in To Review, with Possible Duplicate as in [Label scanning](#label-scanning). From Add Food, the label is read right away, then the review and the amount, with no Read Later. A scanned barcode is saved on the food, so the next scan finds it.

**A misread or unread barcode.** **Enter Barcode…** (at the barcode step, and after a photo in which no barcode was found) takes the digits printed under it, and **Edit Barcode…** (on Product Found, under an unknown barcode, and in a scan's review) corrects one. The digits are checked first: a wrong length or check digit is refused with the reason. In Scan Food the barcode is then looked up again as if it had been scanned, and photos already added stay in their slots. In a scan's review it is matched against your own foods (Possible Duplicate); the values read from the label are never replaced by a product's. A saved food's barcode can't be changed.

**The barcode's photo isn't kept.** A photo the barcode was read from, or that you chose for its barcode, is used only for the barcode, because a barcode is rarely on the front. When two photos are dropped together and one shows the barcode, only the other is kept. Photos you put in a Front or Nutrition Panel slot always stay, whether or not they show a barcode.

**A barcode in the photos.** When the barcode step was skipped with No Barcode, the front and panel photos are also checked for a barcode, on the device. A valid one is kept on the new food, and the front's wins if the two photos differ; in-store codes (price and weight stickers) are never kept. The review's food form shows it, with Edit Barcode… to correct it and Remove Barcode to drop it before saving. If one of your foods already has that barcode, Possible Duplicate lists that food first, and a new food is saved without the barcode, which stays on the existing one. If only the bundled data has it, the barcode is just kept: bundled values are never merged into the label you photographed. The scan never jumps to a match from these photos; matching happens only at the barcode step.

Both files are stored as DEFLATE-compressed blocks of 256 products with an index (1,653 blocks for the US, 108 for Canada): a lookup decompresses one block (about 85 KB) and never the whole file.

The app never looks a barcode up over the network: everything is in the app. Codes for in-store items (variable-weight and coupon prefixes 02, 04 and 2x) are never looked up. UPC-A, UPC-E, EAN-8 and EAN-13 are normalised to 14-digit GTINs. A food's form shows its barcode and, when the bundled data has it, **Listed In** with that source and its licence. That says only that the barcode is there: the food's values may be your own. A food with no barcode has **Add Barcode…** in Edit Food: it opens the same barcode step (titled Add Barcode, with Enter Barcode…) and keeps the code on the food; nothing is looked up, and a code another food already has is refused with the food's name.

**To Review** is at the top of Foods while scans wait, from Scan Food in Foods. The Foods tab (iPhone, iPad) and sidebar row (Mac) show a badge with how many need you: a finished scan or label check, not one still waiting or reading. Scans run one at a time, on the device that took the photos, while the app is open; on iOS, leaving the app asks for extra time to finish the scan in progress, a quiet notification says when one finishes, and an unfinished scan carries on at the next launch. Other devices show it as "Scanning on another device" and can Rescan it once its photos sync. A failed scan can be rescanned or filled in by hand from its photos. Swipe (or Delete on the Mac) dismisses a scan. Reviewing and dismissing are undoable; on iPhone and iPad a banner offers Undo after a dismiss.

**On the Mac**, Scan with Camera… reads the barcode live from the built-in, USB or Continuity Camera camera, and closes by itself on the first valid one. It's shown when a camera is connected or an iPhone is nearby. Barcodes can also be read from a photo of the product: Choose File…, Choose from Photos…, or dropping or pasting a photo in the barcode step or on Foods. File > Scan Food… (⇧⌘O) opens the sheet, where you choose. The Front and Nutrition Panel photos each have Choose File…, Choose from Photos… and Take Photo…, then Replace and Remove. Food > Review Scan… (⇧⌘R) opens the first finished scan in Foods, and Food > Rescan (⌥⌘R) reads the selected scans again. Without Apple Intelligence, barcodes still work; the label photos are kept for filling in by hand or reading later (from Foods).

## Siri and Shortcuts

HealthTracker works with Siri on iPhone and iPad, and with whatever Siri, Shortcuts and Spotlight support macOS 27 gives App Intents. For example:

- "Log a medium apple for lunch", "Log two eggs and a slice of toast for breakfast"
- "Log my weight, 82.4 kilograms"
- "How many calories do I have left?", "How much protein have I had today?"
- "What did I have for breakfast yesterday?", "What's my weight trend this month?"
- "Change that to two servings", "Move the banana to lunch", "Delete the last thing I logged"

The App Shortcuts phrases name the app ("Log food in HealthTracker", "Calories left in HealthTracker") and work before Siri has learned it. Say the name as two words, "Health Tracker": the app lists that as an alternative name, so Siri matches it to the installed app rather than an App Store app with that name. Every action is also in the Shortcuts app.

**What Siri does and doesn't do.**

- **It only logs your own foods.** Each spoken food is matched against your Foods and their serving sizes, ignoring case, accents, plurals and words like "a" or "the". An exact name (or name and brand) with one match is logged straight away. Say no amount and it logs the default the amount screen starts at (your last amount, else one of the label's serving, else 100 ml for a drink, else 100 g or 100 ml). Several possible foods make Siri ask which one, and a spoken amount that fits nothing ("two slices" of a food with no slice serving) makes it ask how much. It never guesses a spoken amount.
- **It never estimates.** If any food in a request isn't in your library, nothing is logged, unless you say its energy yourself: "two slices of pizza at 260 calories each" logs Pizza, 2 slices, 520 kcal as Quick Calories, with no food created. For "two slices of pizza, 260 calories" Siri asks whether that's each or in total. Log Quick Calories in Shortcuts takes a name, energy (calories or kilojoules) and servings directly. Otherwise, for an unmatched food, Siri says which food it couldn't find and offers to open New Food with the name filled in. The rest of the form starts empty. Recipes are foods too: "log a portion of turkey chili" logs the recipe's default amount (one serving), and "two servings" or grams (when the recipe has a cooked weight) work as well. Reference foods aren't matched yet.
- **Several foods go into one meal.** Without a meal or day, it's today's meal for the time (as in the forms), joining that day's meal of the same type if there is one.
- **Deletes always ask first.** Weights imported from Apple Health are read-only: Siri says to change or delete them in the Health app.
- **No undo.** Siri's changes are saved straight away but don't join a window's undo history. Correct them by asking Siri ("change that", "delete that") or in the app.
- **Your device must be unlocked.** Every Siri action, including questions, needs an unlocked device, so health data is never read out from the Lock Screen.
- **On screen.** Log and Weight rows tell Siri which entry they show, so "delete that" acts on the one you're looking at.

**Spotlight.** Foods and logged foods are added to the on-device Spotlight index, so Siri and Spotlight can find "the granola I had Tuesday". Weights, goals and totals aren't indexed: Siri reads them when asked. The index stays on the device. Every save updates it (forms, Siri, Merge Foods and backup restore), and the whole index is rebuilt when the app's index version changes.

**macOS.** The same actions are built for the Mac and appear in Shortcuts and Spotlight there. Whether the new conversational Siri reaches them on macOS 27 hasn't been checked. There are no menu commands for Siri: it's a system entry point, every action it reaches already has a menu command, and the New Food form it opens is the File > New Food form.

Live Siri can't run in CI. The HealthIntents package tests cover the actions against an in-memory store, and a UI test launches with `SIRI_NEW_FOOD=<name>` in the app's environment to check the prefilled New Food form. Live Siri, the Spotlight results and a Siri-logged weight reaching Apple Health need checking on a device.

## CI

Workflow: `.github/workflows/ci.yml`, run on pull requests, on pushes to `main`, every 4 hours (00, 08, 12, 16 and 20 UTC) when `main` has changed, nightly at 04:00 UTC, and by hand (`gh workflow run ci.yml --ref <branch>`). No secrets and no signing identity are used.

- `linux`: runs in the `swift:6.4` container and runs `swift test -Xswiftc -warnings-as-errors` in `Packages/HealthCore`.
- The Apple jobs run in parallel on the GitHub-hosted `xcode-27` runner image. Each one uses `.github/actions/setup-xcode` to select Xcode 27.2, delete the unused tvOS and watchOS simulator runtimes, install XcodeGen and generate the project.
  - `macos` runs `swift test --package-path Packages/HealthStore` and `--package-path Packages/HealthSync` in one step and `Packages/LabelScanning` and `Packages/HealthIntents` in their own steps, then builds the `HealthTracker` scheme with `build-for-testing`, checks build warnings, and runs `test-without-building` (unit tests and the `HealthTrackerUITests` UI tests) on macOS (ad-hoc signing, `CODE_SIGN_IDENTITY=-`).
  - `simulator` runs the same scheme on an iPhone simulator (`CODE_SIGNING_ALLOWED=NO`). Its build also compiles the embedded Apple Watch app for the watchOS Simulator SDK, so a watch compile error or warning fails CI; no watchOS simulator runtime is needed, and no job runs the watch app. After each simulator build and the macOS build, `.github/scripts/check-app-bundles.sh` fails the job if the watch app carries any bundled data file or HealthCore resource bundle, or if the iOS or Mac app lacks `HealthCore_HealthCoreReferenceData.bundle` with its reference food and barcode files. It also runs on an iPad simulator, only in a run with the `all` selection (the `ui-evidence` label, nightly and manual runs; see UI test selection below). Each picks the first device of its kind on the newest iOS runtime, builds with `build-for-testing`, checks build warnings, boots the simulator, then runs `test-without-building`. Failed tests are retried once, and each retried test is reported as a warning.
  - Build warnings fail the job before a simulator boots or a test runs: see [Build warnings](#build-warnings) below.
  - Time limits: every job has `timeout-minutes` (macOS 70, the simulators 80, with 20 minutes for the non-blocking quarantine step), the test steps 35 minutes (macOS) and 50 (simulators), and a full run (the `all` selection, or any run whose rule is "every gate test", such as the 4-hourly run or a change to `UITestSupport.swift`) gets more (macOS 90 and 55, the simulators 110 and 80, from the `changes` job's `full` output) because a slow runner can take over 50 minutes for it. Each test has an XCTest execution time allowance of 5 minutes (10 at most, for a test that sets a longer `executionTimeAllowance`). A test past its allowance fails with a spindump attached.
  - `HealthTracker (iOS Simulator + macOS)` is the required check. It passes when the jobs above passed or were skipped. It merges their `.xcresult` bundles into the `xcresults` artifact, and their screenshots and recordings (exported with `xcrun xcresulttool export attachments`) into the `ui-media` artifact, in `macos/`, `ios/` (`ios-1/` and `ios-2/` when the iPhone tests are sharded, in a run of every gate test; see [UI test shards](#ui-test-shards)) and `ipad/` folders, for embedding in PR descriptions.
  - Each job uploads its artifacts through `.github/actions/upload-diagnostics`, which tries once more after 30 seconds and only warns if both tries fail. Artifacts are for reading results, so an upload the artifact service drops (for example `ENOTFOUND`) never fails a job whose tests passed.

  UI tests can pass `-ui-appearance dark` (with `-ui-testing`) to take dark-mode screenshots, `-seed-quick-logging YES` for realistic sample foods and meals, `-seed-duplicate-foods YES` for a library with likely duplicates, `-seed-recipes YES` for sample recipes, `-seed-restaurant-menu YES` for a saved sample restaurant menu (`RestaurantMenuTests` covers menu import and restaurants, in stub mode), `-seed-empty-meals YES` for a breakfast and lunch logged today, `-seed-trends YES` for about seven months of weigh-ins, meals, goals and Active Energy, `-seed-long-history YES` for weekly weigh-ins over the two years before that, `-seed-reminders YES` for Breakfast and Weight reminders on, `-reminder-permission granted|denied|revoked` to answer the notification permission from a stub instead of the system alert, and `-open-reminder breakfast|lunch|dinner|weight` to deliver a reminder tap at launch (`-open-reminder-in-background`, with the same values, delivers it the first time the app goes to the background).

### UI test selection

A UI test is a **gate test** or an **evidence test**. An evidence test exists only to take screenshots of an appearance or a state (dark mode, larger text, an empty or denied state) and asserts nothing a gate test or a package test doesn't. Its name starts with `testEvidence`. Everything else is a gate test, so a test without the prefix is never left out of a full run. `.github/scripts/ui-test-selection.sh` turns the rules into `xcodebuild` arguments, for CI and the Mac VM presets alike, and holds the iPad list and the map from changed files to gate test classes (below).

| Run | macOS and iPhone | iPad |
| --- | --- | --- |
| Ready pull request | Unit tests, the core set (when a changed path reaches it), `SmokeTests`, the classes the changed files reach up to the time cap, and the evidence tests of the UI test classes the PR changes. One macOS job and one iPhone job. | Not run |
| Draft pull request | Not run | Not run |
| Pull request with the `ui-evidence` label | Everything | The full iPad list |
| Push to `main` | As for a PR but with no evidence tests, from the files changed since the newest passing `main` run (every gate test when those files can't be listed) | Not run |
| Every 4 hours (00, 08, 12, 16, 20 UTC), when `main` changed since the newest completed scheduled run | Every gate test, no evidence tests, quarantined tests non-blocking | Not run |
| Nightly (04:00 UTC), or a manual run | Everything | The full iPad list |

A pull request run doesn't prove that every screen works: it runs the core set and the classes its files reach, within the cap. A regression in a class it deferred or didn't select merges, and the next full run on `main` finds it.

- A changed class, for evidence, is a changed `HealthTrackerUITests/<Class>.swift` file, counted over the whole PR. `UITestSupport.swift` selects no evidence class, but it runs every gate test.
- **Which gate tests a PR runs.** The map (`gate_map` in `ui-test-selection.sh`, kept by hand) takes each changed path, over the whole PR (a renamed file counts under both names), to the gate classes that reach it, found by reading the tests' sections and launch arguments. Each line is `PREFIX Class...` (those classes, most relevant first), `PREFIX smoke` (`SmokeTests` only), `PREFIX core` or `PREFIX all`. A PR always runs the unit tests, `SmokeTests`, the classes of any changed `HealthTrackerUITests` file and, when a changed path reaches `core`, the **core set**: `SmokeTests`, `LoggingFlowTests`, `AddFoodTests` and `TodayTests`. It then adds the mapped classes one at a time while their seconds in `ui-test-durations.txt` fit the **cap** of 450 seconds (about 9 to 11 minutes of tests; the always-run classes count but are never dropped). A class that doesn't fit is deferred to the next full run on `main`, and the `changes` job's step summary names each deferred class.
- Only `HealthTrackerUITests/UITestSupport.swift` (and the `ui-evidence` label) still runs every gate test on a PR. Everything else is mapped, however shared: HealthStore, the app shell, `Shared`, `Sections`, `Today`, `project.yml`, `Config/` and the workflows reach the core set, while docs, HealthCore, the unit tests, the watch app, the map files (`.github/scripts/ui-test-*`) and `scripts/check-ui-test-map.sh` select `SmokeTests` only. A path the map doesn't list also reaches the core set, so a new test class needs no entry, and a new feature folder needs one in `ui-test-selection.sh` (`--check` warns until it has).
- The `changes` job runs `scripts/check-ui-test-map.sh` on every event: `ui-test-selection.sh --check` (every entry matches a tracked path and names a class that exists; the durations table and the quarantine list are valid; folders with no entry only warn) and `test-ui-test-selection.sh` (fixtures for the map). Run it before pushing a change to the map, a UI test class or a feature folder (about a minute), so a rename can't leave the map stale.
- A narrow macOS or iPhone run fails if it ran no test at all. It always includes `SmokeTests`, so a stale class name in the map is caught by `--check`, not by this.
- **Draft pull requests** run only `changes` and `linux`. The required check passes, with "draft PR" in its summary. Mark the PR ready for review to run the Apple jobs; converting it back to a draft cancels them.
- Add the `ui-evidence` label to run everything (every evidence test, the full iPad list and every gate test), for example to get iPad screenshots, or when a PR changes a screen without changing its test class, then re-run the workflow (adding a label doesn't start a run). The label is read when the run starts. It doesn't make a draft run the Apple jobs. Add it once, when the code is final, and remove it after.
- A skipped iPad job counts as passed. When evidence tests or the iPad job run, their failures fail the required check. An iPad job given classes that ran no test fails.
- **Quarantine.** `.github/scripts/ui-test-quarantine.txt` lists tests known to fail on unchanged `main`, one `Class/test #ISSUE` per line (the file's header gives the entry and exit rules). Blocking runs skip them. A separate, non-blocking step runs them in the 4-hourly and nightly runs and in a PR that changes that test's file, and reports a failure as a warning only. A test joins the list through a PR that links the failed `main` run and the tracking issue, and leaves it through a PR that links non-blocking runs where it passed.
- **Docs-only commits.** A ready PR skips the Apple jobs for a commit that changes only docs-only paths when its newest green run (one whose macOS job ran) is an ancestor of the head. Any doubt runs the jobs.
- The nightly, 4-hourly and manual runs have their own concurrency groups, so they never cancel a `main` run or each other. When one of them, or a push to `main`, fails, the `report` job opens a "Full CI run failed" issue, or comments on the open one. The comment names the kind of run and links the commits since the last passing full run, which are the suspects. Whoever fixes it closes the issue.
- Evidence tests launch once per seed and switch the colour scheme in place with `setAppearance(_:in:)` (`UITestSupport.swift`). Larger text keeps its `-UIPreferredContentSizeCategoryName` launch argument, because SwiftUI can't change what UIKit draws. On iOS a sheet that is already open keeps its scheme, so switch before presenting it, or present it again.

- The `linux` job and the Apple jobs are skipped when only docs, plans (`.ai/`), `.claude/`, the Mac VM scripts (`scripts/mac-vm/`) or release and Renovate config change. The `changes` job decides, and the required checks still pass. A pull request is judged over its whole diff. A push to `main` is compared with the newest passing `main` run, and runs every job if that comparison isn't available. Scheduled and manual runs always run everything.

### UI test shards

The iPhone tests of a full run (every gate test: the 4-hourly, nightly and manual runs, the `ui-evidence` label and a `UITestSupport.swift` change) take about 50 minutes on one runner, so they run as two shards (`iOS Simulator (iPhone 1/2)` and `(iPhone 2/2)`) on two runners in parallel, each about half as long. A pull request that isn't a full run has one iPhone job, kept short by the cap.

- The `changes` job asks `ui-test-selection.sh --shard-count` how many shards the selection needs. It adds up the seconds in `.github/scripts/ui-test-durations.txt` (per class: gate, then evidence; measured from real runs) for the classes the run includes. A full run from 900 seconds is two shards, otherwise one job named `iOS Simulator (iPhone)`. A narrow run is always one job, so no second runner starts for it.
- Each shard runs `ui-test-selection.sh --shard K/N ios`: `-only-testing:` arguments for its share of the classes the single job would run (every class in a full run), with the evidence skips for them. Classes go longest first onto the lighter shard, and the unit tests go with one of them. Every class is in exactly one shard. A class the table doesn't list counts as 60 seconds and is dealt out by name, round-robin, so a new class always runs. `test-ui-test-selection.sh` checks the split.
- Each shard builds the app itself (about 2 minutes), checks warnings, boots and settles its own simulator, and keeps the watchdog, retries and time limits. Building once and sharing it with `build-for-testing` and an artifact would put a build job before both shards, which costs more than building twice in parallel.
- Artifacts are named per shard: `xcresults-ios-1`, `ui-media-ios-1`, `hang-diagnostics-ios-1` and the same with `-2`, and `ui-media`'s folders are `ios-1/` and `ios-2/`. A one-job run still uses `ios`.
- `HealthTracker (iOS Simulator + macOS)` is unchanged: it fails if any shard fails.
- To refresh the table, download the Test step logs of a recent full run's iPhone shards (`gh api --allow-escape-sequences repos/OWNER/REPO/actions/jobs/JOB_ID/logs`) and run `.github/scripts/ui-test-durations.sh LOG...`. `--check` fails if the table names a class that no longer exists.
- `scripts/mac-vm/run.sh ios` still runs all the iPhone tests on one VM.

### UI test time budget

Each macOS and iPhone job adds a "UI test budget" table to its job summary. For every UI test class it shows the gate seconds, the class's budget in seconds, the app launches, the launch budget and the evidence seconds, then a total row. Seconds come from the same parser as the durations table. A launch is one `Launch ca.furrypaws.healthtracker.app.dev` activity inside a gate test; `testEvidence` tests don't count, and a test that was retried counts the launches of its last run. A class over its seconds or launch budget is marked `over` and gets a warning annotation, and so does the total. A class with no line in the budget file shows `no budget`. The iPad job has no budgets. The step is report only: it never fails a run.

`.github/scripts/ui-test-budget.txt` holds one line per class: seconds and launches for macOS, then for the iPhone (`-` where a class doesn't run). A class's seconds are the slowest measured full run plus 15%, rounded up to 5 seconds. Its launches are the measured count, exactly, because launches don't depend on runner speed. A new class needs a line. A launch-budget warning means a test now launches the app more often than planned: add the check to an existing flow, or raise the line on purpose. The pull request that takes a test off `ui-test-quarantine.txt` also raises its class's line.

To refresh `ui-test-budget.txt` and `ui-test-durations.txt`, start a full run (`gh workflow run ci.yml --ref <branch>`), download the Test step logs of the macOS job and both iPhone shards (`gh api --allow-escape-sequences repos/OWNER/REPO/actions/jobs/JOB_ID/logs`), and run `.github/scripts/ui-test-durations.sh LOG...` for the durations table and `.github/scripts/ui-test-budget.sh macos|iphone LOG...` for the budget comparison. Use at least two full runs and take the slowest.

### Build warnings

CI fails on any build warning, so new code must build warning-free:

- The package steps (HealthCore on Linux; HealthStore, HealthSync, LabelScanning and HealthIntents on macOS) pass `-Xswiftc -warnings-as-errors`, so a warning is a compile error in the log, with its file and line.
- The `macos` and `simulator` jobs read the warnings from their build's result bundle (`.github/scripts/check-build-warnings.sh`, using `xcrun xcresulttool get build-results`, the list Xcode's Issue navigator shows). Each warning is shown as an annotation on its file and line, on the PR's Files tab and the run's summary, and the "Check build warnings" step fails. It runs straight after the build, so a run with warnings stops there and reports no test results.
- Runtime log lines such as `CoreData: warning: …`, and the `::warning::` lines CI writes itself (retried tests), don't count.

Locally, warnings stay warnings: Xcode and `swift build` don't fail on them. To see them as CI does, build clean (warnings only show when a file is recompiled) and check Xcode's Issue navigator, or run `swift build --build-tests -Xswiftc -warnings-as-errors` in a package, or `scripts/mac-vm/run.sh packages` and `scripts/mac-vm/run.sh build`, which runs CI's check on a macOS and an iPhone build (see `docs/mac-vm.md`).

Other workflows:

- `pr-title.yml` checks that each PR title is a conventional commit. PRs are squash-merged, so the title becomes the commit on `main`.
- `release-please.yml` runs on pushes to `main`. It keeps a release PR open with the next version and `CHANGELOG.md` entry, and creates a tagged GitHub release when that PR is merged. The version is also written to `MARKETING_VERSION` in `project.yml`. It uses the default `GITHUB_TOKEN`, so release PRs don't trigger CI.

Lint workflow changes with `actionlint` (the `xcode-27` label is declared in `.github/actionlint.yaml`). The repository is public, which keeps macOS runner minutes free.

## Layout

```
project.yml                XcodeGen spec (source of truth for the Xcode project)
HealthTracker/             App sources (SwiftUI): App/, Sections/, Settings/, Backup/, Health/ (iOS sync coordinator),
                           Foods/ and RestaurantImport/ (restaurant menu page and PDF reading, preview)
HealthTrackerWatch/        Apple Watch app sources (SwiftUI, watchOS 26); links HealthCore only
HealthTrackerTests/        App unit tests
HealthTrackerUITests/      UI tests (screenshots for PRs)
docs/                      Reference docs (backup format, Mac VMs, TestFlight)
scripts/mac-vm/            Set up and run jobs on the optional UTM Mac VMs
Config/                    xcconfig with the iCloud sync and PCC switches; Local.xcconfig.example
Packages/HealthCore/       Foundation-only Swift package (logic and its tests); RestaurantMenus/ reads menus,
                           and its test fixtures (an invented restaurant) come from make-fixtures.py
Packages/HealthStore/      Apple-only SwiftData package (schema, migrations, container)
Packages/LabelScanning/    Apple-only label scanning (Vision OCR, Foundation Models)
LabelScanningEvaluation/   Label photo fixtures and expected values for the evaluation
Packages/HealthSync/       Apple-only HealthKit sync package (gateway, engine); linked on iOS only
Packages/HealthIntents/    Apple-only Siri and Shortcuts package (App Intents, Spotlight indexing)
.github/workflows/ci.yml   CI
.github/workflows/testflight.yml
                           Signs and uploads TestFlight builds
.github/actionlint.yaml    Declares the xcode-27 runner label for actionlint
.ai/strikethroo/           Strikethroo plans and config
.claude/skills/            Strikethroo skills
```

## Data sources and licences

The reference foods and barcode data are data, not code, and stay under their own licences, separate from the GPL licence below. The reference food sources allow commercial use and ask only for attribution, with no share-alike, so they are compatible with GPLv3 and the App Store permission. Open Food Facts adds share-alike terms for its database (below). No logos are used, and no source endorses the app.

| Source | Citation | Licence |
| --- | --- | --- |
| [Canadian Nutrient File 2026](https://open.canada.ca/data/en/dataset/1b6139bd-ed7e-4043-bc28-ff00e10f3109) | Canadian Nutrient File, Health Canada, 2026 | [Open Government Licence – Canada 2.0](https://open.canada.ca/en/open-government-licence-canada) and Health Canada's terms: values may not be modified (only re-expressed per serving); not an official version or endorsed by Health Canada; provided as is; a reference, not medical advice. Contains information licensed under the Open Government Licence – Canada. |
| [USDA FoodData Central](https://fdc.nal.usda.gov/): Foundation Foods (October 2026), SR Legacy (April 2018) and Survey Foods (FNDDS 2021–2023, October 2024 release) | U.S. Department of Agriculture, Agricultural Research Service, Beltsville Human Nutrition Research Center. FoodData Central. Available from https://fdc.nal.usda.gov/. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) (public domain); USDA asks to be cited. |
| [CoFID 2021](https://www.gov.uk/government/publications/composition-of-foods-integrated-dataset-cofid) (McCance and Widdowson's) | Public Health England (2021). McCance and Widdowson's The Composition of Foods Integrated Dataset 2021. | [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/). Contains public sector information licensed under the Open Government Licence v3.0. |
| [USDA FoodData Central](https://fdc.nal.usda.gov/): Branded Foods (barcodes; October 2026) | U.S. Department of Agriculture, Agricultural Research Service, Beltsville Human Nutrition Research Center. FoodData Central. Available from https://fdc.nal.usda.gov/. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) (public domain); USDA asks to be cited. FoodData Central's licensing statement covers Branded Foods with no further terms, although its values come from food industry data providers. Not endorsed by the USDA. |
| [Open Food Facts](https://world.openfoodfacts.org) (barcodes; snapshot of 2026-12-04) | Open Food Facts contributors | Database: [Open Database License (ODbL) 1.0](https://opendatacommons.org/licenses/odbl/1-0/); contents: [Database Contents License (DbCL) 1.0](https://opendatacommons.org/licenses/dbcl/1-0/). Contains information from Open Food Facts, made available under the ODbL 1.0. Not endorsed by Open Food Facts. |

**Open Food Facts and the ODbL.** The bundled `Barcodes-CA.bin` is a derivative database of Open Food Facts, so it is offered under the ODbL 1.0 itself, as a separate file in this public repository (`Packages/HealthCore/Sources/HealthCoreReferenceData/Resources/Barcodes-CA.bin`); the app's code stays under the GPL. The ODbL asks for attribution (the credit above and on the Food Data Sources screen), for the derivative database to be shared under the ODbL (it is published here in a documented format, JSON Lines in standard DEFLATE blocks as described in `BarcodeCatalogue`, and the generator and pin reproduce it), and that it not be wrapped in technical restrictions without also offering an unrestricted copy (the repository copy is that). App Store distribution with FairPlay therefore relies on the public copy. Product photos (CC BY-SA) are never bundled, and values are never merged with other sources, so the file can be removed cleanly. Values the user changes on their own device, such as an applied correction, are their data and aren't published. This is a reading of the licence, not legal advice; recheck it against the ODbL text and Open Food Facts' licence page before each release.

**Restaurant menus.** The app ships no restaurant data. A menu you [import](#restaurant-menus) is your own copy of what that restaurant published: it stays with your data (device, iCloud and backups), and shared recipe files never include a menu. A food you copied from a menu is an ordinary food, so sharing a recipe that uses it includes its name, brand and nutrition. No restaurant endorses or is affiliated with the app.

The app shows the same credits on its Food Data Sources screen. They are defined, with the pinned downloads, in `Packages/HealthCore/Sources/ReferenceFoodSources/PinnedSources.swift`.

### Regenerating the reference foods

`ReferenceFoods.json` is generated, never edited by hand. The generator isn't part of the app build or CI. To regenerate it (on Linux or a Mac, with `unzip` and `sha256sum` or `shasum` installed):

```sh
cd Packages/HealthCore
swift run -c release ReferenceFoodsGenerator
git diff --exit-code Sources/HealthCoreReferenceData/Resources/ReferenceFoods.json
```

It downloads about 40 MB of pinned files (cached in `--cache DIR`, or the temporary directory, so a re-run skips the download), checks their SHA-256 hashes, maps every row with the mappers, and rewrites the file in about a minute. It prints each source's counts and lists the rows it skipped (no energy value, no name, or a code two foods share). The output is reproducible byte for byte, so `git diff --exit-code` passes unless the pins or mappers changed. To move to a new release, update its URL and hash in `PinnedSources.swift`, regenerate, and review the diff.

### Regenerating the barcode files

`Barcodes-CA.bin` and `Barcodes-US.bin` are generated, never edited by hand, the same way.

`Barcodes-CA.bin`: The generator downloads Open Food Facts' pinned Parquet dump from Hugging Face (about 7.8 GB, cached like the others), checks its SHA-256, and extracts the Canadian rows with DuckDB, which it runs through [`uv`](https://docs.astral.sh/uv/) (`Scripts/extract-openfoodfacts.py`; DuckDB is a generator-only tool, MIT licensed, and isn't in the app). It needs `uv` and `curl`:

```sh
cd Packages/HealthCore
swift run -c release ReferenceFoodsGenerator --barcodes
git diff --exit-code Sources/HealthCoreReferenceData/Resources/Barcodes-CA.bin
```

It keeps products sold in Canada that aren't obsolete, with a barcode that isn't an in-store code, a name, energy in kcal, no Open Food Facts data-quality errors and at least one unique scan, and writes them sorted by GTIN in the same compressed blocks as the US file. It reads the file back and checks every product before it finishes. `--curve` also prints the share of scans covered and the file size at a range of cut-offs; in the pinned snapshot:

| Products kept | Scans covered | File size |
| --- | --- | --- |
| 1,110 (5 or more scans) | 19.6% | 0.09 MB |
| 7,295 (2 or more) | 44.4% | 0.51 MB |
| 25,000 (the old cut-off) | 73.6% | 1.53 MB |
| 27,461 (1 or more; shipped) | 77.7% | 1.69 MB |
| 95,627 (every eligible product) | 77.7% | 5.20 MB |

Open Food Facts publishes a moving dump, so the pin is a dated snapshot: to move to a newer one, follow the comment on `openFoodFactsCanada` in `PinnedSources.swift`, regenerate, and review the counts it prints.

`Barcodes-US.bin` comes from FoodData Central's pinned Branded Foods CSV download (about 450 MB, cached like the others, or given with `--zip FILE`). It needs `curl` and `unzip`; the 3 GB of CSV files are streamed out of the zip, never unpacked to disk:

```sh
cd Packages/HealthCore
swift run -c release ReferenceFoodsGenerator --barcodes --region US
git diff --exit-code Sources/HealthCoreReferenceData/Resources/Barcodes-US.bin
```

It keeps one row per barcode (the latest `available_date`, then the highest `fdc_id`), with a valid GTIN that isn't an in-store code, a name and energy, maps nutrients through the same numbers as the reference foods (values as published; vitamins A and D reported only in IU are left out), and takes the per-100 ml basis when the serving is in ml. It reads the file back and checks every product before it finishes, in about three minutes. The output is reproducible byte for byte: the compressor is HealthCore's own (`Deflate`), so it doesn't depend on a system zlib. The file is committed directly rather than with Git LFS, because CI clones the repository on every run. To move to a new release, update `fdcBrandedFile` in `PinnedSources.swift`, regenerate, and review the counts it prints.

## App icon

The app icon is temporary. It is an original carrot, drawn for this project from a few flat shapes, and it is under the project's licence (see below). It is not from SF Symbols, whose terms don't allow symbols in app icons. The source is in `HealthTracker/Resources/AppIcon/`.

## License

Copyright (C) 2026 Andrew Berry and HealthTracker contributors.

HealthTracker is free software: you can redistribute it and/or modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version. See [`LICENSE`](LICENSE).

It includes an additional permission under GPLv3 section 7 that allows distribution through app stores such as the Apple App Store, as long as the full source stays freely available under the same terms. See [`LICENSE-EXCEPTION.md`](LICENSE-EXCEPTION.md). Contributions are accepted under the same license and exception.

HealthTracker is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.
