# Regenerate the bundled data

The Reference Foods file and the two barcode files are generated from pinned downloads. This page shows how to rebuild each one, and how to move to a newer release of a source. You need this only when a source publishes a new release or a mapping rule changes.

The generator, `ReferenceFoodsGenerator`, isn't part of the app build or CI. Never edit the generated files by hand.

Every run is reproducible byte for byte, so `git diff --exit-code` passes unless a pin or a mapper changed.

## Before you start

- Swift, on Linux or a Mac.
- `unzip`, `curl`, and `sha256sum` or `shasum`.
- For the Canadian barcode file only: [`uv`](https://docs.astral.sh/uv/), and room for a 7.8 GB download.

Downloads are cached in `--cache DIR`, or the temporary directory, so a second run skips them.

## Reference Foods

```sh
cd Packages/HealthCore
swift run -c release ReferenceFoodsGenerator
git diff --exit-code Sources/HealthCoreReferenceData/Resources/ReferenceFoods.json
```

It downloads about 40 MB of pinned files, checks their SHA-256 hashes, maps every row, and rewrites the file in about a minute. It prints each source's counts and lists the rows it skipped: no energy value, no name, or a code two foods share.

To move to a new release, update its URL and hash in `PinnedSources.swift`, regenerate, and review the diff.

## Canadian barcodes

```sh
cd Packages/HealthCore
swift run -c release ReferenceFoodsGenerator --barcodes
git diff --exit-code Sources/HealthCoreReferenceData/Resources/Barcodes-CA.bin
```

The generator downloads Open Food Facts' pinned Parquet dump from Hugging Face, checks its SHA-256, and extracts the Canadian rows with DuckDB, which it runs through `uv` (`Scripts/extract-openfoodfacts.py`). DuckDB is a generator-only tool, MIT licensed, and isn't in the app.

It keeps products that:

- are sold in Canada and aren't obsolete;
- have a barcode that isn't an in-store code;
- have a name and energy in kcal;
- have no Open Food Facts data-quality errors;
- have at least one unique scan.

It writes them sorted by GTIN, then reads the file back and checks every product before it finishes.

Open Food Facts publishes a moving dump, so the pin is a dated snapshot. To move to a newer one, follow the comment on `openFoodFactsCanada` in `PinnedSources.swift`, regenerate, and review the counts it prints.

### Why the cut-off is one scan

`--curve` prints the share of scans covered and the file size at a range of cut-offs. In the pinned snapshot:

| Products kept | Scans covered | File size |
| --- | --- | --- |
| 1,110 (5 or more scans) | 19.6% | 0.09 MB |
| 7,295 (2 or more) | 44.4% | 0.51 MB |
| 25,000 (the old cut-off) | 73.6% | 1.53 MB |
| 27,461 (1 or more; shipped) | 77.7% | 1.69 MB |
| 95,627 (every eligible product) | 77.7% | 5.20 MB |

Keeping every product with at least one scan covers as many scans as keeping every eligible product, in a third of the size.

## US barcodes

```sh
cd Packages/HealthCore
swift run -c release ReferenceFoodsGenerator --barcodes --region US
git diff --exit-code Sources/HealthCoreReferenceData/Resources/Barcodes-US.bin
```

The generator downloads FoodData Central's pinned Branded Foods CSV, about 450 MB, or takes it from `--zip FILE`. The 3 GB of CSV files are streamed out of the zip, never unpacked to disk. It takes about three minutes.

It keeps one row per barcode: the latest `available_date`, then the highest `fdc_id`. Each row needs a valid GTIN that isn't an in-store code, a name and energy. Nutrients are mapped through the same numbers as the Reference Foods, with values as published. Vitamins A and D reported only in IU are left out. A serving in ml gives the per-100 ml basis.

To move to a new release, update `fdcBrandedFile` in `PinnedSources.swift`, regenerate, and review the counts it prints.

## How the files stay reproducible

- The compressor is HealthCore's own (`Deflate`), so the output doesn't depend on a system zlib.
- The files are committed directly rather than with Git LFS, because CI clones the repository on every run.

## Related

- [Data sources and licences](data-sources.md)
- [Label scanning and barcodes](label-scanning.md)
