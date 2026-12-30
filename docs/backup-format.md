# HealthTracker backup format

A HealthTracker backup is one `.htbackup` file holding every synced record. It is a standard zip archive, so it is meant to be readable and usable without the app. The types live in `Packages/HealthCore/Sources/HealthCore/Backup/` (`HealthBackup`, `HealthBackupCodec`), and the zip container in `Packages/HealthCore/Sources/HealthCore/Archive/` (`ZipArchive`).

Samples are committed in `Packages/HealthCore/Tests/HealthCoreTests/Fixtures/`: `backup-v1.json` (version 1), `backup-v2.htbackup` (version 2; re-encoding it as version 2 reproduces its bytes), `backup-v2-infozip.zip` (the same data re-zipped with Info-ZIP inside a top-level folder), `backup-v3.htbackup` (version 3, with a restaurant menu; re-encoding it as version 3 reproduces its bytes) and `backup-v4.htbackup` (version 4, with nutrient goals; re-encoding it reproduces its bytes).

## Archive

Rename the file to `.zip` and any unzip tool opens it. (Double-clicking a `.htbackup` opens HealthTracker instead.) The entries are, in order:

- `backup.json`, first, deflated. The JSON described below.
- `photos/food-<n>.jpg`, stored (not compressed, as JPEG is already compressed): a food's thumbnail. `<n>` comes from the food's `id`, which reads `food-<n>`. An unsafe or duplicate `id` (or one whose files would clash with another food's) falls back to `food-<position>`.
- `photos/food-<n>-panel.jpg`, stored: the same food's scanned nutrition panel, with the same `<n>` as its thumbnail (a food with a panel and no thumbnail still gets one).
- `photos/scan-<n>-front.jpg` and `photos/scan-<n>-panel.jpg`, stored: the photos of the n-th pending scan.

Photos follow `backup.json` in record order. Entry times are the backup's `exportedAt` (1980-01-01 when it has none).

Readers ignore entries they don't know, and accept all entries inside one top-level folder, as zipping a folder makes. A photo field that names a missing entry counts as absent.

## Top level

| Key | Type | Required | Meaning |
| --- | --- | --- | --- |
| `format` | string | yes | Always `"healthtracker-backup"`. Files without it are rejected. |
| `formatVersion` | integer | yes | The format version. Currently `4`. |
| `exportedAt` | date | no | When the backup was made. |
| `appVersion` | string | no | The exporting app's version, for people reading the file. |
| `foods` | array | yes | Foods (see below). |
| `meals` | array | yes | Meals, each holding its food entries. |
| `weights` | array | yes | Weights. |
| `calorieGoals` | array | yes | Calorie goals. |
| `dailyActivity` | array | yes | Daily Active Energy. |
| `pendingScans` | array | no | Label scans waiting for review, with their photos. Absent when there are none, and in files from before barcode scanning. |
| `weightGoal` | object | no | The weight goal. Absent when none is set, and in files from before weight goals; either restores as no goal. |
| `userProfile` | object | no | The birth date, sex and height the maintenance estimate uses. Absent when never saved, and in files from before weight goals; either restores as no profile. |
| `restaurantMenus` | array | no | Saved restaurant menus, each holding its items. Absent when there are none, and in files from before version 3; either restores as no menus. |
| `nutrientGoals` | array | no | Protein goals and sodium limits, with their history. Absent when there are none, and in files from before version 4; either restores as no nutrient goals. |

Keys are written in sorted order and pretty-printed, so two backups diff cleanly.

## Conventions

- **Dates** are ISO 8601 in UTC with milliseconds, such as `"2026-11-02T12:30:00.000Z"`. Whole seconds (`"2026-11-02T12:30:00Z"`) are also accepted.
- **Time zones** are IANA identifiers (`"America/Toronto"`). A meal's time zone decides which day it is on; a goal's and an activity record's decide which day they start.
- **Units** are canonical, whatever the device displays: weight in kilograms, energy in kcal, and other nutrients in g, mg or µg (see `Nutrient.unit`).
- **Nutrients** are objects keyed by `Nutrient` raw value (`energy`, `totalFat`, `sodium`, `vitaminA`, …), as the store holds them. A missing key means unknown, not zero.
- **Label basis** is one of `{"serving": {"_0": <serving size>}}`, `{"per100Grams": {}}` or `{"per100Milliliters": {}}`.
- **Serving sizes** are `{"name": "1 cup", "grams": 80, "milliliters": 250, "kind": "serving"}`, with `grams`, `milliliters` and `kind` optional. `kind` is `"serving"` (the label's serving) or `"package"` (at most one per food); it is absent when a size is neither, and in older files, which restore with no kind.
- **Amounts** are one of `{"servings": {"_0": 1.5, "servingName": "1/2 cup"}}`, `{"grams": {"_0": 125}}` or `{"milliliters": {"_0": 250}}`.

## Records

Every record field is optional when read, so one odd value never makes the whole file unreadable. When restoring, a missing or unreadable optional value falls back to the app's default (for example an empty brand, or the meal type the time of day suggests). A record missing a **required** field is skipped instead, and the confirmation says how many: a default there would be wrong data, and could reach Apple Health. The required fields are:

| Record | Required |
| --- | --- |
| Food | `name`, `labelBasis`, `nutrients` (a skipped food skips its ingredients) |
| Recipe ingredient | `amount` (above zero), `labelBasis`, `nutrients` |
| Meal | `timestamp` (a skipped meal skips its entries) |
| Food entry | `amount` (above zero), `labelBasis`, `labelNutrients` |
| Weight | `origin` of `app`, `timestamp`, `kilograms` (above zero) |
| Calorie goal | `effectiveFrom`, `kilocalories` |
| Nutrient goal | `nutrient` (not empty), `effectiveFrom`, and either `amount` (zero or more) or `cleared` of `true` |
| Daily activity | `day`, `activeKilocalories` |
| Pending scan | `frontPhoto`, `panelPhoto` or `result`; for a correction, a `foodID` of a restored food |
| Weight goal | `goalKilograms` (above zero) |
| User profile | nothing |
| Restaurant menu | `identifier`, `name` (not empty) |

**Food**: `id` (unique within the file only), `name`, `brand`, `notes`, `labelBasis`, `servingSizes` (besides the label's own), `nutrients` (for `labelBasis`), `createdAt`, `modifiedAt`, `thumbnail` (the archive path of a JPEG, such as `photos/food-1.jpg`: the product front from a label scan, or a recipe's photo; up to 1024 px for photos saved since foods kept their panel photo, smaller before; absent in files from before label scanning), `panelPhoto` (the archive path of a JPEG of the scanned nutrition panel, such as `photos/food-1-panel.jpg`; absent for recipes, for foods saved before foods kept their panel photo, and in older files), `isFavorite` (`true` when starred; absent in files from before favourites, which restore as not favourite), and for recipes `recipeServings`, `recipeCookedWeightGrams`, `incompleteNutrients` and `ingredients` (all absent in files from before recipes, which restore as plain foods), and `referenceID` (the bundled reference food it was copied from, such as `cnf:1696`; absent for other foods and in files from before reference foods), and `barcode` (the product's 14-digit GTIN, such as `00055577102145`, for a food saved from a barcode scan; absent for other foods and in files from before barcodes), and for recipes `rating` (whole stars from 1 to 5; absent when unrated and in files from before ratings, which restore as unrated; a value outside 1 to 5 restores as unrated), and for recipes `recipeMethod` (the method, as plain text) and `recipeSourceURL` (the link the recipe came from, as a string, exactly as the recipe editor shows it), each absent when the recipe has none and in files from before recipe methods and source links, which restore with neither, and `menuItemID` (the restaurant menu item it was copied from: the menu's `identifier`, `/` and the item's `key`, such as `4F2E9C1B-7A35-4D0E-B6C8-92D1E5A7F304/fries|`; kept even when that menu is gone; absent for other foods and in files from before version 3).

A **recipe** is a food with `recipeServings` set. Its `labelBasis` is one serving named `serving` (with the cooked weight divided by the servings as its grams, when `recipeCookedWeightGrams` is known), and its `nutrients` are per serving, calculated from the ingredients. A restore keeps those values as they are; the app recalculates a recipe only when it or one of its ingredients is edited. `incompleteNutrients` lists `Nutrient` raw values whose amounts are partial sums because some ingredients don't state them (absent when none are); a restore ignores names it doesn't know.

**Recipe ingredient** (inside a recipe's `ingredients`, in the recipe's order): `foodID` (the ingredient food's `id`, which may be another recipe; absent when that food was deleted), `amount`, then the snapshot of that food's label the recipe was last calculated from: `name`, `brand`, `labelBasis`, `servingSizes`, `nutrients` and `incompleteNutrients`. Last, `createdAt`. An ingredient whose food is gone keeps its snapshot, so the recipe keeps its nutrition.

**Meal**: `timestamp`, `timeZone`, `mealType` (`breakfast`, `lunch`, `dinner` or `snack`), `note`, `entries`.

**Food entry** (inside a meal): `syncID` (UUID, also the Apple Health sync identifier), `healthSyncVersion`, `foodID` (the food's `id`; absent when the food was deleted after logging), `name` and `brand` as logged, `amount`, `labelBasis`, `servingSizes` and `labelNutrients` (the label snapshot taken when logged), `createdAt`, `incompleteNutrients` (as on a food, when logged from a recipe with incomplete sums), `isQuickCalories` (`true` for a quick calories entry: calories, and any protein, carbohydrate and fat, typed per serving with no food, so it has no `foodID` and a restore never links one; absent means false, as in files from before quick calories). Nutrients eaten = `labelNutrients` scaled from `labelBasis` to `amount`.

**Weight**: `syncID`, `healthSyncVersion`, `timestamp`, `kilograms`, `note`, `origin` (`app` or `health`), and for Health-origin weights `healthSourceName` and `healthSampleUUID`. Health-origin weights are exported for people reading the file, but a restore never brings them back: they are Health's data, and Health sync keeps them current.

**Calorie goal**: `effectiveFrom` (start of the first day, in `timeZone`), `timeZone`, `kilocalories`, `createdAt`, `source` (`"weightGoal"` when the goal was set with Use This Goal from the weight goal; absent when it was entered by hand, as in files from before sources were recorded; an unknown value reads as entered). The goal for a day is the latest one starting on or before it.

**Nutrient goal**: `nutrient` (a `Nutrient` raw value, such as `protein` or `sodium`; one the app doesn't know is kept, and not shown), `amount` (in the nutrient's unit; whether it is an amount to reach or to stay under follows from the nutrient, so the file doesn't say), `cleared` (`true` when there is no goal from this day, and then there is no `amount`; otherwise absent), `effectiveFrom` (start of the first day, in `timeZone`), `timeZone`, `createdAt`, `updatedAt`. `cleared` is explicit because an unreadable `amount` counts as missing: a goal with a damaged amount is skipped, never read as cleared. The goal for a nutrient on a day is the latest one starting on or before it, and the latest `updatedAt` when two start on the same day. A restore replaces the device's nutrient goals with the file's, one per nutrient and day.

**Daily activity**: `day` (start of the day, in `timeZone`), `timeZone`, `activeKilocalories`, `updatedAt`.

**Pending scan**: a label scan running in the background or waiting for the user's review. `createdAt`, `modifiedAt`, `deviceID` (the installation that took the photos and runs the scan), `barcode` (the scanned GTIN, if any), `isCorrection` (`true` when it checks an existing food rather than drafting a new one), `foodID` (for a correction, the food's `id`), `frontPhoto` and `panelPhoto` (archive paths of JPEGs, such as `photos/scan-1-front.jpg`), `state` (`waiting`, `scanning`, `ready` or `failed`) and `result` (once read: `{"draft": {"_0": {"label": …, "flags": […]}}}` with the scanned label in the app's value types and the fields to check, `{"unavailable": {"message": …, "canOpenSettings": …}}` or `{"failed": {"message": …}}`). The result is AI output that the user hasn't reviewed: a restore brings the scan back for review, and never applies it. Pending scans aren't in the CSV export.

**Weight goal**: `goalKilograms` (the weight to reach), `startKilograms` (the trend weight when the goal weight was set or last changed; absent when there was no trend yet), `targetDay` (start of the day to reach the goal by, in `timeZone`; absent without a target date), `timeZone`, `createdAt`, `updatedAt`. There is at most one. A restore replaces the device's goal with the file's, keeping its start weight.

**User profile**: `birthDate`, `sex` (`female` or `male`; absent when not set, and any other value restores as not set), `heightCentimetres`, `createdAt`, `updatedAt`. Every field is optional. There is at most one, and a restore replaces the device's.

**Restaurant menu**: `identifier` (UUID; the `menuItemID` of a food copied from the menu starts with it), `name` (the restaurant's), `createdAt`, `modifiedAt`, `importedAt` (when items were last imported), `sourceURL` (the last import's link; absent when it was a file), `sourceFileName` (the last import's file name; absent when it was a link) and `items`, in the menu's order. A restore replaces all the device's menus with the file's. Menus aren't in the CSV export.

**Menu item** (inside a menu's `items`): `key` (the name and serving text in lower case, joined by `|`; it identifies the item within its menu, so when a menu repeats a name and serving the key also ends with the heading, a number or both), `name`, `section` (the heading it's listed under), `servingText` (the serving as printed, such as `219 g`), `servingGrams`, `servingMilliliters` and `nutrients` (for one serving, as the restaurant states them). `key`, `name` and `nutrients` are required: an item without them, or with an unreadable value, is left out and the rest of the menu is kept. Items left out this way aren't in the confirmation's count of skipped records.

Not included: display unit preferences (per device), Health sync state such as query anchors and written versions (per device), and pending Health deletions (sync bookkeeping).

## Versions

- Adding an optional field to a record does **not** change `formatVersion`. Readers ignore keys they don't know, so older apps read newer files, and fields an older file lacks take defaults.
- `formatVersion` goes up when existing data has to be read differently, or when an older app restoring the file would silently lose a whole kind of record. Version 2 moved photos out of the JSON into archive entries. Version 3 added restaurant menus (`restaurantMenus`, and a food's `menuItemID`); its layout is otherwise version 2's. Version 4 added nutrient goals (`nutrientGoals`); everything else is as in version 3. Every backup is written as version 4, with or without nutrient goals. The app keeps reading every earlier version.
- A file with a higher `formatVersion` than the app knows is refused, with a message to update the app. Reading it as an older version could restore wrong values, or drop records.
- Every schema change in `Packages/HealthStore` must add its fields here and in `HealthBackup`; `BackupTests.theBackupCoversEveryStoredProperty` fails until it does.

## Version 1

Version 1 is a single UTF-8 JSON file, `HealthTracker Backup <date>.json`, with photos as base64 strings in the same fields (a food's `thumbnail` and `panelPhoto`, a pending scan's `frontPhoto` and `panelPhoto`). Everything else is as above. The app still reads it, and restores it as before; the fixture `backup-v1.json` must keep passing.

## Shared recipe files

A recipe shared from the app is a `.htrecipe` file. It is the same container as a backup (`HealthBackupCodec`'s zip archive, with the same JSON conventions), with `recipe.json` first instead of `backup.json`. The types are `SharedRecipe` and `SharedRecipeCodec` in `Packages/HealthCore/Sources/HealthCore/Backup/`. A recipe file is imported whole or not at all, and it is never a backup: Restore from Backup refuses it with a pointer to Import Recipe File….

Top level of `recipe.json`:

- `format`: always `"healthtracker-recipe"`. A file without it isn't a recipe file, even when it holds a `recipe.json`.
- `formatVersion`: `1`.
- `exportedAt` and `appVersion`: when and by which app version the file was made, for people reading it.
- `recipeID`: the `id` of the shared recipe among `foods`.
- `foods`: the shared recipe, then every food its ingredients use, nested recipes included, each once, with `id`s `food-1`, `food-2`, … (unique within the file only).

The records are the backup's `Food` and `RecipeIngredient` (see Records), so a recipe file reads like a small backup. Shared: `id`, `name`, `brand`, `labelBasis`, `servingSizes`, `nutrients`, `incompleteNutrients`, `referenceID`, `barcode`, the recipe fields (`recipeServings`, `recipeCookedWeightGrams`, `recipeMethod`, `recipeSourceURL`, `ingredients`) and, for recipes only, `thumbnail`. Left out, as private to the sender: a food's `notes`, `isFavorite`, `rating`, `createdAt`, `modifiedAt` and `menuItemID` (it names an item in the sender's own menus), an ingredient's `createdAt`, the thumbnail of a plain food, and any food's `panelPhoto` (the label's values are in the record). A received `panelPhoto` is dropped. Nothing else from a backup (meals, entries, weights, goals, activity, scans, restaurant menus) is in the file.

Photos are archive entries as in a backup: `photos/food-<id>.jpg`, stored, one per recipe with a photo. A photo field that names a missing entry counts as absent, and a photo that isn't a JPEG, is over 1 MB or belongs to a plain food is dropped.

Reading validates the whole file. It is refused as damaged when `recipeID` isn't a recipe in `foods`, a food reached from it lacks `name`, `labelBasis` or `nutrients`, a recipe lacks a positive `recipeServings` or any ingredients, an ingredient's `amount` isn't above zero or doesn't convert against the label the import will use (a nested recipe's calculated serving, a plain food's label, or the snapshot when its food was deleted), a number (amount, serving weight or volume, servings, cooked weight, nutrient) is negative or over 1,000,000, an `id` repeats, a recipe contains itself, or the file holds more than 2,000 foods, 200 recipes or 500 ingredients in one recipe. Foods the root doesn't reach (only recipes' ingredients are followed) are ignored. A file over 50 MB is refused as too large, before it is read, and one whose entries would expand past 200 MB is refused as damaged before anything is inflated.

Versions follow the backup's rules (see Versions): an added optional field doesn't change `formatVersion`, every earlier version keeps decoding, and a higher version than the app knows is refused with a message to update. Opening a file decides between a recipe and a backup by its content (`recipe.json` or `backup.json`), not its name.

The sample is `shared-recipe-v1.htrecipe` in the fixtures folder (re-encoding it reproduces its bytes); it must keep passing.

## CSV export

Export as CSV writes two files into the chosen folder. Both are RFC 4180 CSV in UTF-8 (no byte-order mark), with CRLF line ends, `.` as the decimal separator, at most two decimals, and fields containing commas, quotes or line breaks quoted. Dates are `yyyy-MM-dd` and times `HH:mm`.

**`HealthTracker Food Log <date>.csv`**: one row per food entry, by meal time. Columns: `Date`, `Time`, `Time Zone` (the meal's), `Meal`, `Food`, `Brand`, `Amount`, `Unit` (`g`, `ml` or the serving name), then one column per nutrient in label order, named with its unit (`Energy (kcal)`, `Fat (g)`, …, `Sodium (mg)`, …, `Vitamin A (µg)`, …), scaled to the amount eaten. An unknown nutrient is an empty cell. Meals without entries have no rows.

**`HealthTracker Weights <date>.csv`**: `Date`, `Time`, `Time Zone`, `Weight (kg)`, `Note`, `Source` (`HealthTracker` or the Health source's name). Weights store no time zone, so dates and times use the exporting device's, named in the `Time Zone` column.

CSV is export-only. Goals and Active Energy are in the JSON backup only.

## Related

- [Back up and restore](guide/backup.md): what a backup holds and what a restore replaces.
- [Share a recipe](guide/recipes.md#share-a-recipe): how a `.htrecipe` file is made and opened.
