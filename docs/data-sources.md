# Data sources and licences

HealthTracker ships two kinds of bundled data: the Reference Foods, and the barcode files that *Scan Food* searches. This page lists where each comes from and the licence it is under.

The data is data, not code. It stays under its own licences, separate from the app's GPL licence. No logos are used, and no source endorses the app.

## Sources

| Source | Citation | Licence |
| --- | --- | --- |
| [Canadian Nutrient File 2026](https://open.canada.ca/data/en/dataset/1b6139bd-ed7e-4043-bc28-ff00e10f3109) | Canadian Nutrient File, Health Canada, 2026 | [Open Government Licence – Canada 2.0](https://open.canada.ca/en/open-government-licence-canada) and Health Canada's terms: values may not be modified (only re-expressed per serving); not an official version or endorsed by Health Canada; provided as is; a reference, not medical advice. Contains information licensed under the Open Government Licence – Canada. |
| [USDA FoodData Central](https://fdc.nal.usda.gov/): Foundation Foods (October 2026), SR Legacy (April 2018) and Survey Foods (FNDDS 2021–2023, October 2024 release) | U.S. Department of Agriculture, Agricultural Research Service, Beltsville Human Nutrition Research Center. FoodData Central. Available from https://fdc.nal.usda.gov/. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) (public domain); USDA asks to be cited. |
| [CoFID 2021](https://www.gov.uk/government/publications/composition-of-foods-integrated-dataset-cofid) (McCance and Widdowson's) | Public Health England (2021). McCance and Widdowson's The Composition of Foods Integrated Dataset 2021. | [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/). Contains public sector information licensed under the Open Government Licence v3.0. |
| [USDA FoodData Central](https://fdc.nal.usda.gov/): Branded Foods (barcodes; October 2026) | U.S. Department of Agriculture, Agricultural Research Service, Beltsville Human Nutrition Research Center. FoodData Central. Available from https://fdc.nal.usda.gov/. | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) (public domain); USDA asks to be cited. FoodData Central's licensing statement covers Branded Foods with no further terms, although its values come from food industry data providers. Not endorsed by the USDA. |
| [Open Food Facts](https://world.openfoodfacts.org) (barcodes; snapshot of 2026-12-04) | Open Food Facts contributors | Database: [Open Database License (ODbL) 1.0](https://opendatacommons.org/licenses/odbl/1-0/); contents: [Database Contents License (DbCL) 1.0](https://opendatacommons.org/licenses/dbcl/1-0/). Contains information from Open Food Facts, made available under the ODbL 1.0. Not endorsed by Open Food Facts. |

The reference food sources allow commercial use and ask only for attribution, with no share-alike, so they are compatible with GPLv3 and the App Store permission. Open Food Facts adds share-alike terms for its database, described below.

The app shows the same credits under *Settings* > *About* > *Food Data Sources*, and *Help* > *Food Data Sources* on the Mac. They are defined, with the pinned downloads, in `Packages/HealthCore/Sources/ReferenceFoodSources/PinnedSources.swift`.

## Rules for the data

- **Values are kept as published.** Canadian Nutrient File values may never be modified, under Health Canada's terms. They may only be re-expressed per serving.
- **Values are never merged across sources.** Each food and each barcode comes whole from one source.
- **The files are generated, never edited by hand.** See [Regenerate the bundled data](regenerate-data.md).
- **A new source needs a licence check.** It must be compatible with GPLv3 and with App Store distribution. Flag it before adding it.

## What the Reference Foods include

The catalogue has 22,443 foods (`ReferenceFoods.json`, about 10.3 MB): every row of each source that states an energy value.

- **Left out:** the 84 rows without an energy value (33 CoFID rows, mostly spices and stock cubes, 50 USDA Foundation Foods, and FNDDS's "Milk, human", which has no nutrients), and the two CoFID rows that share one food code.
- **USDA survey foods (FNDDS):** 5,431 foods as Americans eat them, with household portions in grams. They are tagged as US recipes and never merged with USDA's other rows, even where they overlap.
- **Branded rows:** the Canadian Nutrient File's manufacturer-supplied rows and USDA's branded rows are old manufacturer data, shipped as published and tagged with their source.
- **CoFID:** trace ("Tr") becomes 0 and "N" becomes unknown. Its carbohydrate excludes fibre, so UK foods show "UK figures exclude fibre." Rows "weighed with" bones, skin or stones give values per 100 g of the food as weighed.
- **Volumes:** a portion named only by a volume ("250 ml", "1 cup", "1 fl oz", "1 tbsp") also records that volume, so the food can be logged in millilitres through its measured weight. USDA's customary units use their US definitions (1 cup = 236.588 ml). A qualified measure ("1 cup, diced"), a container ("1 can (284 ml)") or a dry amount ("amount to make 250ml") keeps its weight only.

## Open Food Facts and the ODbL

The bundled `Barcodes-CA.bin` is a derivative database of Open Food Facts, so it is offered under the ODbL 1.0 itself, as a separate file in this public repository: `Packages/HealthCore/Sources/HealthCoreReferenceData/Resources/Barcodes-CA.bin`. The app's code stays under the GPL.

The ODbL asks for three things, and this is how the project meets each:

- **Attribution.** The credit above and on the *Food Data Sources* screen.
- **Share-alike for the derivative database.** It is published here in a documented format: JSON Lines in standard DEFLATE blocks, as described in `BarcodeCatalogue`. The generator and the pin reproduce it.
- **No technical restrictions without an unrestricted copy.** The repository copy is that copy. App Store distribution with FairPlay therefore relies on the public copy.

Product photos (CC BY-SA) are never bundled, and values are never merged with other sources, so the file can be removed cleanly. Values the user changes on their own device, such as an applied correction, are their data and aren't published.

This is a reading of the licence, not legal advice. Recheck it against the ODbL text and Open Food Facts' licence page before each release. [Issue #153](https://github.com/deviantintegral/healthtracker/issues/153) tracks the check.

## Restaurant menus

The app ships no restaurant data. A menu the user [imports](guide/restaurant-menus.md) is their own copy of what that restaurant published.

- It stays with their data: on the device, in iCloud and in backups.
- A shared recipe file never includes a menu. A food copied from a menu is an ordinary food, so sharing a recipe that uses it includes its name, brand and nutrition.
- No restaurant endorses the app or is affiliated with it.

## Related

- [Regenerate the bundled data](regenerate-data.md)
- [Foods and Reference Foods](guide/foods.md)
- [Label scanning and barcodes](label-scanning.md)
