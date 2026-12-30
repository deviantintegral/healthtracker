# Architecture

HealthTracker is a SwiftUI app for iPhone, iPad and Mac, with an Apple Watch companion. Its logic lives in a Swift package with no Apple-only imports, so it builds and tests on Linux. This page says what each part owns and how the data is stored.

The rules that follow from this design, such as which helper a write must go through, are in [`AGENTS.md`](../AGENTS.md).

## The parts

| Part | What it owns | Imports |
| --- | --- | --- |
| `Packages/HealthCore` | Every rule and calculation: nutrition maths, goals, trends, search order, sync decisions, the backup format, UI wording that several screens share. | Foundation only. Tested on Linux. |
| `Packages/HealthStore` | Persistence: the SwiftData schema, the migration plan, the model container, and the helpers every write goes through. | SwiftData. No UI frameworks. |
| `Packages/HealthSync` | Apple Health sync. Only `HealthKitGateway` imports HealthKit. | HealthKit. Linked on iOS only. |
| `Packages/HealthIntents` | Siri, Shortcuts and Spotlight. | App Intents, Core Spotlight. No UI frameworks, no HealthKit. |
| `Packages/LabelScanning` | Reading a nutrition label from photos, and suggesting what a restaurant menu's unrecognised column holds. | Vision, Foundation Models. No UI frameworks, no network. |
| `HealthTracker/` | The app: SwiftUI views that draw what the packages compute. `RestaurantImport/` also loads a restaurant's page (WebKit) or PDF (PDFKit) for HealthCore to read. | SwiftUI, and AppKit or UIKit only through representables. |
| `HealthTrackerWidgets/` | The *Calories* widget for iPhone, iPad and Mac. It keeps no store: the app writes the day's figures to an App Group file, which it reads. It links HealthCore only. | SwiftUI, WidgetKit. |
| `HealthTrackerWatch/` | The watch app. It keeps no store, only the latest snapshot in an App Group file, and links HealthCore only. | SwiftUI, WatchConnectivity. |

The split has one purpose: a rule should be testable without a simulator. If you find yourself writing an `if` in a view that decides what the user's data means, it belongs in HealthCore.

HealthCore has a second product, `HealthCoreReferenceData`, which holds the bundled food and barcode files and the only code that loads them. The iPhone and Mac app and HealthStore link it. The watch app and the widget don't, so they carry none of those files.

## Storage

Data is stored with SwiftData. `HealthStoreContainer.make(_:)` builds the container for one of three configurations:

| Configuration | What it is | Used by |
| --- | --- | --- |
| `.inMemory` | Nothing on disk. | UI tests (the app is launched with `-ui-testing`) and previews. |
| `.local()` | A store in Application Support, with CloudKit off. | The default build. |
| `.cloudKit(containerIdentifier:)` | The same store, mirrored to the user's private iCloud database. | Builds with `HEALTHTRACKER_CLOUDKIT`. See [iCloud sync for developers](icloud-sync.md). |

The schema is versioned. Each change adds a `VersionedSchema` (the newest is `SchemaV17`) and a stage in `HealthStoreMigrationPlan`.

The *Calories* widget reads one small file, `WidgetSnapshot.json`, in an App Group. It holds a day's calories, goal and macros, with no food names, meals or weights. The app rewrites it, so it is never a source of data.

Device-local state lives outside the synced store: Apple Health query anchors in their own `SyncState` configuration, and preferences, reminder settings, the welcome's state and the sync status record in `UserDefaults`.

## Data model

Models live in `Packages/HealthStore`.

- **`Food`**: a reusable item in *My Foods*. It stores its label basis (per serving, per 100 g or per 100 ml), named serving sizes and nutrient amounts. It may also have a photo of the product front, a photo of the nutrition panel, a barcode, a favourite flag, and the Reference Food it was copied from (`referenceID`, such as `cnf:1696`) or the restaurant menu's food it was copied from (`menuItemID`). Nutrients come from the `Nutrient` catalogue in HealthCore and are stored as JSON keyed by raw value, so adding a nutrient needs no schema change.
- **Recipes**: a recipe is a `Food` with a servings count, an optional cooked weight, method, source link, photo and rating, and ordered `RecipeIngredient` rows. Its per-serving nutrition is calculated by HealthCore's `RecipeCalculator` and stored in the food's ordinary label fields, so search, logging and Apple Health treat it like any other food. `RecipeGraph` refuses loops and orders recalculation so inner recipes come first. A loop that two devices create by editing at once is reported, not followed. A deleted ingredient's row stays, with its snapshot, so the recipe keeps its nutrition.
- **`RestaurantMenu`**: a restaurant's menu that the user imported: its name, its foods with their stated nutrition (one JSON value, a CloudKit asset), and where and when they were last imported. HealthCore's `RestaurantMenus/` reads and checks it, and only `RestaurantMenuStore` writes it. A food copied from a menu is linked only by `menuItemID`, so changing or deleting a menu never changes foods. See [Restaurant menus for developers](restaurant-menus.md).
- **`Meal`**: a time-stamped group of entries with a type (breakfast, lunch, dinner or snack) and the time zone it was logged in. Deleting a meal deletes its entries.
- **`FoodEntry`**: one logged amount (servings, grams or millilitres) of a food. It stores a snapshot of the food's name and nutrients at the time it was logged, so editing or deleting the food later doesn't change history. A Quick Calories entry is a `FoodEntry` with no food.
- **`WeightEntry`**: body weight in kilograms. Its origin is the app or Apple Health.
- **`CalorieGoal`**: a daily goal in kcal with the day it takes effect. The goal for a day is the latest one effective on or before it.
- **`WeightGoal`**: the goal weight and an optional target date. There is at most one. Progress, projection and recommendation are computed, never stored.
- **`UserProfile`**: birth date, sex and height, used only to estimate maintenance calories.
- **`DailyActivity`**: *Active Energy* for a day, imported from Apple Health.
- **`PendingScan`**: label photos waiting to be read or reviewed.
- **`PendingHealthDeletion`**: a synced tombstone left when an app weight or logged food is deleted, so whichever iPhone or iPad syncs next deletes its Health samples.
- **`HealthSyncState`**: this device's Apple Health bookkeeping. It is device-local and never mirrors to iCloud.

### What is computed, not stored

- **Daily totals.** `DaySummary.load(day:in:)` computes them from the day's entries each time, and marks a nutrient total incomplete when some entries don't record it.
- **Calories remaining.** Goal − eaten + *Active Energy*.
- **Trends.** `TrendLoader` in HealthStore reads the records, and `TrendReport` in HealthCore computes every number: ranges, weekly and monthly buckets, averages and the weight trend's smoothing. The trend is a time-weighted exponential moving average with a factor of 0.1 per day: after a gap of *d* days, the new day's average gets a weight of 1 − 0.9^*d*.
- **Weight goal figures.** HealthCore's `Goals/` computes maintenance, the recommendation, the projection, warnings and the progress text.

### Units and preferences

Storage is always kilograms and kilocalories. Display units are preferences in `UserDefaults` (`PreferenceKey`), with defaults from the locale.

With iCloud sync on, the two units sync through iCloud key-value storage. `PreferenceMirror` copies changes both ways, and HealthCore's `PreferenceSyncRule` decides which value wins: a unit already in iCloud wins at launch, a device's explicit choice is uploaded when iCloud has none, and a locale default is never uploaded.

## Undo

Undo is recorded by the app, not by SwiftData. User edits go through `ModelContext.edit(undoManager:_:)` in HealthStore, which saves and registers the undo. That is why each change in the app is one undo step, and why a change that Siri or the watch makes (with no undo manager) doesn't join a window's history.

## Related

- [`AGENTS.md`](../AGENTS.md)
- [Set up a development environment](development.md)
- [Backup format](backup-format.md)
- [Apple Health sync](health-sync.md)
