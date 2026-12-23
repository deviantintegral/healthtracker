# Label scanning fixtures

Real product photos for evaluating nutrition label scanning (Strikethroo plan 5). Each folder is one product:

- `front.jpg`: the product front (name, brand, size).
- `panel.jpg`: the Nutrition Facts panel.

This repository is public, so every photo is processed before it is committed:

1. **Crop to the packaging.** Remove the background, and as much of hands and the surroundings as possible.
2. **Resize.** Cap fronts at 2048 px on the longest side. Keep panels at their cropped native resolution, because small label text is what OCR is tested on.
3. **Re-encode as JPEG** (quality about 85), so the photos preview on GitHub.
4. **Strip all metadata except the colour profile.** This removes GPS, capture time, camera model, and HEIC auxiliary images such as depth mattes and HDR gain maps:

   ```sh
   exiftool -all= --icc_profile:all -overwrite_original -r LabelScanningEvaluation/Fixtures
   ```

5. **Check that no GPS data is left.** The following command should print nothing:

   ```sh
   exiftool -r -if '$gps:all' -p '$Directory/$FileName' LabelScanningEvaluation/Fixtures
   ```

6. **Write the expected values.** Copy `expected.template.json` to `<product>/expected.json` and enter the label's values. `name` is the everyday name a shopper would use: the product line first, then the variety or flavour, using only words on the package, and repeating the brand when it is the product line ("Doritos Nacho Cheese", not "Nacho Cheese"; "WowButter Creamy"). Every other value is as printed, in canonical units (energy in kcal; fats, carbohydrate, fibre, sugars and protein in g; cholesterol, sodium, potassium, vitamin C, calcium and iron in mg; vitamins A and D in µg). Leave out nutrients the label doesn't state. Set `status` to `verified` once you've checked the values against the package.
7. **Review before committing.** Look at each photo once more: git history keeps anything that is pushed. The LabelScanning tests fail if any fixture has GPS metadata or a malformed `expected.json`.

## Expected values

Each product folder has an `expected.json`. All five products' values were transcribed from the photos by Claude (AI), checked against the photos again, and confirmed by the fixtures' owner on 2026-12-23, so they are marked `"status": "verified"`. A new product's values stay `"draft"` until they are confirmed.

## Running the evaluation

The evaluation scans every product 3 times with the real on-device model. It reports per-field accuracy for the first scan, flag precision and recall, latency and the prompting strategy used, and whether the OCR text and the drafts matched across the 3 scans, with the fields that differed. The report names the macOS version, because a model update in a new OS release can change the output. It needs Apple Intelligence, so it doesn't run on CI. On an Apple silicon Mac with Apple Intelligence turned on:

```sh
LABEL_SCANNING_EVALUATION=1 swift test --package-path Packages/LabelScanning --filter Evaluation
```

The report is written to `LabelScanningEvaluation/latest-report.md` (not committed). Running it on an iPhone needs an app-hosted test target, which doesn't exist yet. Until someone runs it, scanning accuracy is **not measured**.
