# Label scanning and barcodes

*Scan Food* turns a barcode, or two photos of a package, into a food. This page covers how the label is read and checked, how the bundled barcode files work, and how accuracy is measured.

For how to scan, see [Scan a food](guide/scan-food.md).

## Where the code is

| Where | What it holds |
| --- | --- |
| `Packages/LabelScanning` | Vision OCR and the Foundation Models reading. No UI frameworks. |
| HealthCore | The rules: normalising the model's rows, checking them against the OCR text, GTIN handling, duplicate matching, and the barcode file reader. Tested on Linux. |
| HealthStore | `PendingScan` (a scan waiting to be read or reviewed), `BarcodeFoodStore`, `Food.replaceLabel` and `Food.merge`. |
| `HealthTracker/Scanning/` | The sheets, and `PendingScanRunner`, which reads queued scans. |

Two rules shape all of it. The app never saves AI output by itself: a scan only fills in the food form, and the user reviews and saves. And the scanning pipeline makes no network calls, unless a build-flagged model tier is chosen.

## How a label is read

Reading works on iPhone and on Apple silicon Macs with Apple Intelligence.

### 1. Read the text

Vision's document recognition reads the photos' text and the panel's table, on the device.

### 2. Ask the model for a draft

Apple's on-device Foundation Models model gets the photos plus that text, and fills in a structured draft: the name, brand, label basis, serving sizes and nutrient rows as printed.

- It first asks for structured output with the photos attached. If that fails, it transcribes the photos to text and then structures the text.
- Photos are scaled down or dropped until the prompt fits the model's context window.
- It uses greedy sampling: the model picks its most likely answer rather than sampling one. So the same photos give the same draft with the same model.
- The name is the one a shopper would use: the product line, then the variety, using only words on the package.

### 3. Normalise and cross-check

HealthCore turns the rows into app values: English and French names, decimal commas, kJ to kcal, salt to sodium. Then it compares them with the nutrient rows the panel's OCR text states clearly, meaning one nutrient name followed by its amount.

| The OCR text… | What happens to the value |
| --- | --- |
| has a clear row that is missing from the model's rows, or differs | The text's amount is used, and flagged. |
| has no clear row for it | The model's value is kept. It is flagged when the text confirms at least half of the model's other values. |
| states energy only in kilojoules | It can confirm the model's Calories, or fill them when missing. It never replaces them. |

What counts as a clear row: a name with a missing or wrong first letter still counts when only one long nutrient name fits. Two amount columns give no clear row. Neither does a row under a nutrient ("Soluble Fiber", "Other Carbohydrate"), or a number split at its thousands ("1 046 kJ").

A row whose name OCR damaged further can confirm the model's value, but never fills or replaces one. There are two kinds: a one-word name split in two ("Calorie s 150"), and a name in two languages where both sides point at the same nutrient though a letter after the first is off ("Sugers / Sucnes 1 g"). It is ignored when another line names the nutrient clearly with an amount. When its amount differs from the model's, it counts for nothing, and the model's value is treated as having no clear row.

Nothing is estimated. A value taken from the text is always flagged.

### 4. Check the values

HealthCore then flags:

- energy that doesn't match 4, 4 and 9 kcal per gram of carbohydrate, protein and fat;
- a part larger than the nutrient it belongs to;
- an impossible amount per 100 g;
- a missing serving weight;
- Calories that neither reading has;
- unrecognised rows;
- fields the model wasn't sure about;
- a word of the name or brand that neither photo's text has;
- a well-known brand without its spaces ("Oldelpaso" for Old El Paso);
- a brand that is only a claim on the package ("Family Recipe"), and the name when it holds that claim.

The name check allows for OCR's misreadings: a letter off in a longer word, a word split in two or joined to its neighbours, and Cyrillic or Greek lookalike letters. The name and brand are only flagged, never changed.

The checks for a joined brand and for a claim use short lists in HealthCore's `BrandChecks`, because the photos' text can't settle either: the words are on the package. Nothing in the text tells "OLDELPASO" from a brand that is one word, such as "Philadelphia", so a joined brand that isn't on the list isn't flagged. A test checks that both lists leave every brand in the bundled Canadian barcode file alone.

### 5. Open the form

The food form opens filled in, with suspect fields marked and the photos alongside. If Apple Intelligence is off, unsupported or still downloading, the form opens blank with the photos and the reason.

The entry point for all of this is `LabelDraftBuilder.build(from:front:panel:)`.

## When the reading happens

- **From *Foods*,** *Read Label* stores the photos as a `PendingScan` through `PendingScan.queue` and closes the sheet. `PendingScanRunner` reads queued scans one at a time, oldest first, on the device that took the photos. The sheet itself never reads.
- **From Add Food in the Log,** the label is read right away, because the food is about to be logged.

Add Food's photo step starts what it can before the user chooses *Read Label*: the model is loaded when the sheet opens, each photo's text is read as soon as it is added, and the prompt is sized once both photos are in. Replacing, removing or swapping a photo redoes only the work that depended on it, and closing the sheet stops it all. The model gets exactly the same prompt either way.

On iOS, leaving the app asks for extra time to finish the scan in progress. A quiet notification says when one finishes, and an unfinished scan carries on at the next launch.

The on-device model also suggests names for recipes made from a meal. It gets only the foods' names, on the device, never over the network, and the name only pre-fills the recipe editor.

## Photos

| Photo | Size | Kept |
| --- | --- | --- |
| A saved food's front and panel | 1024 px on the longest side, JPEG, quality 0.8 | With the food. Synced and backed up with it. |
| A scan waiting in *To Review* | 2048 px on the longest side, JPEG | Until the scan is reviewed or dismissed. Synced, so another device can review it. |
| Photos taken in Add Food | | Dropped when the sheet closes. |
| A photo the barcode was read from | | Never. |

## Barcodes

### Lookup order

A scanned barcode is matched against the user's own foods first, then the bundled barcode files. The device region's file is searched first: a device in the US searches the US file first, and every other region the Canadian file first. When both files have a barcode, the first file's product is used whole. Values are never merged between files. The order lives only in `BarcodeCatalogue.searchOrder`.

The app never looks a barcode up over the network.

### The bundled files

| File | Products | Size | Source |
| --- | --- | --- | --- |
| `Barcodes-CA.bin` | 27,461 | About 1.7 MB | Products sold in Canada from [Open Food Facts](https://world.openfoodfacts.org) |
| `Barcodes-US.bin` | 423,079 | About 21.6 MB | Branded Foods from USDA [FoodData Central](https://fdc.nal.usda.gov/) |

Both hold name, brand, serving and package size, and nutrition per 100 g or 100 ml. Both are stored as DEFLATE-compressed blocks of 256 products with an index: 108 blocks for Canada and 1,653 for the US. A lookup decompresses one block, about 85 KB, and never the whole file.

Coverage, measured against Open Food Facts scan counts:

- **Canada:** the file's products account for about 78% of scans of Canadian products. That is as high as the file can go under its rules. Of the other 22% of scans, about 13% are of products without energy per 100 g and 7% are of products with data-quality errors.
- **United States:** about 46% of Open Food Facts' most-scanned US products are in the file.

To rebuild the files, see [Regenerate the bundled data](regenerate-data.md).

### GTINs

UPC-A, UPC-E, EAN-8 and EAN-13 are normalised to 14-digit GTINs. Codes for in-store items, with the variable-weight and coupon prefixes 02, 04 and 2x, are never looked up or kept. The rules are HealthCore's `GTIN`.

Bundled product names are often in capitals. `ProductNameCasing` re-cases the name for display ("Peanut Butter", not "PEANUT BUTTER"). It never changes a value.

## Private Cloud Compute

Set `HEALTHTRACKER_PCC = YES` in `Config/Local.xcconfig` to also offer Apple's larger server model, which is tried before the on-device one. It sends the photos to Apple's servers, and for a [restaurant menu](restaurant-menus.md#column-suggestions) an unrecognised column's header and up to three of its cells. It needs Apple's managed entitlement and so a paid developer account.

The flag adds the `HEALTHTRACKER_PCC` compilation condition and switches to an entitlements file with `com.apple.developer.private-cloud-compute`. That key name comes from Apple's developer forums, not Apple's documentation, and is **unverified**. Without the flag, the app contains no Private Cloud Compute code.

Add a model tier only through Foundation Models' `LanguageModel` protocol, passed to `LabelScanner` as a `ScanModel`.

## Fixtures and the evaluation

`LabelScanningEvaluation/Fixtures` holds real label photos with their expected values, and a recording of what OCR and the model returned for each. HealthCore's `LabelScanReplayTests` replays the recordings on Linux and in CI, without Apple Intelligence.

The evaluation scans every product with the real on-device model. It needs an Apple silicon Mac with Apple Intelligence turned on, so it doesn't run on CI or in a VM:

```sh
LABEL_SCANNING_EVALUATION=1 swift test --package-path Packages/LabelScanning --filter Evaluation
```

Its report shows per-field accuracy and each stage's time. Change the model's instructions and `@Guide` descriptions only with an evaluation run before and after.

Accuracy is measured on five products only. See the [fixtures README](../LabelScanningEvaluation/Fixtures/README.md) for the latest figures, and for how to add a product. The repository is public, so crop each photo, strip its metadata and review it before you commit.

In Instruments, the app's `LabelScanning` signposts (subsystem `ca.furrypaws.healthtracker`) mark the same stages the report times.

### In CI

CI runs the LabelScanning tests with a stubbed model, plus a check that no fixture has GPS metadata. UI tests launch with `-stub-label-scanner YES` to scan without a camera or model. See [UI tests](ui-tests.md#launch-arguments).

## Related

- [Scan a food](guide/scan-food.md), for people using the app
- [Regenerate the bundled data](regenerate-data.md)
- [Data sources and licences](data-sources.md)
- [`AGENTS.md`](../AGENTS.md)
