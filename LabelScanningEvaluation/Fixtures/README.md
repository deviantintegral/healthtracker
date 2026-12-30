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

## Recordings

The evaluation writes each product's `recording.json`: for each of its 3 runs, the OCR text of both photos (transcript, lines and table rows), the model's raw reading and strategy (or why there was no draft), with the macOS version and scan language. Commit it with the photos, after reading it as you would the photos, because it holds their text. Never edit it by hand: a later run of the evaluation replaces it.

`LabelScanReplayTests` in HealthCore's tests builds a draft from each recorded run and scores it against `expected.json`, on Linux and in CI, without Apple Intelligence:

```sh
cd Packages/HealthCore && swift test --filter LabelScanReplay
```

It fails when a field is wrong and isn't in its known-miss list, when a field that is right without the photos' text is wrong with it, when a wrong nutrient value isn't flagged, when a right value has a flag that isn't a correction, when a listed miss's flag differs from the list, and when a listed miss is now right. It skips a product with no recording. The list is `knownMisses` in `Packages/HealthCore/Tests/HealthCoreTests/LabelScanReplayTests.swift`: one entry per product, field and run, saying whether the draft flags it and why it's wrong. After new recordings or a rule change, remove the entries that no longer miss, and add one only for a miss you accept.

The expected values, the recording format, the scoring and the attribution are in `LabelScanEvaluation`, a target in HealthCore's package that only tests link, so the replay test and the evaluation share one copy.

## Running the evaluation

The evaluation scans every product 3 times with the real on-device model. It scores every scan, and a field counts as right only when it's right in all 3. It reports per-field accuracy, flag precision and recall, flags by reason, the values filled or replaced from the label's text (not counted against precision), latency and the prompting strategy used, and whether the OCR text and the drafts matched across the 3 scans, with the fields and OCR lines that differed. For each wrong field it says where the value was lost: OCR, the model or the normaliser. It also rewrites each product's `recording.json`. The report names the macOS version, because a model update in a new OS release can change the output. It needs Apple Intelligence, so it doesn't run on CI. On an Apple silicon Mac with Apple Intelligence turned on:

```sh
LABEL_SCANNING_EVALUATION=1 swift test --package-path Packages/LabelScanning --filter Evaluation
```

The report is written to `LabelScanningEvaluation/latest-report.md` (not committed). Running it on an iPhone needs an app-hosted test target, which doesn't exist yet.

**Measured accuracy.** On 2026-12-23 (macOS 27.3.1, 5 products, 3 scans each), 72 of 78 fields were right on every scan: every nutrient value and every basis and serving size. The 6 misses are names and brands (Dole's word order, one Doritos scan, Just Soup's name and brand, Old El Paso's name and brand). Replayed through the current rules, four of them are flagged on every scan: Just Soup's and Old El Paso's. The model alone had 66 of 78 right: the check against the label's text corrected 6 nutrient values, each flagged. No right value is flagged, apart from the corrected ones. Five products are too few to say how other labels will do.
