import HealthCore

/// The source files the generator downloads, pinned by SHA-256, and how
/// each source is credited. The wording follows each source's licence and
/// terms (see plan 11's Research Findings); the app shows it from the
/// catalogue's header.
public enum PinnedSources {
    public static let fdcFoundation = ReferenceSourceInfo.File(
        dataset: .fdcFoundation,
        version: "October 2026",
        url: "https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_foundation_food_json_2026-10-29.zip",
        sha256: "dd414cc9f1a132626bad354ef6655972c78b44aff14f16114dc899708663c579"
    )

    public static let fdcSRLegacy = ReferenceSourceInfo.File(
        dataset: .fdcSRLegacy,
        version: "April 2018",
        url: "https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_sr_legacy_food_json_2018-04.zip",
        sha256: "0fe8ae486a2c8eb42cb96413f058deb51863a46c8fb8eeb4b1fb45006dd338ef"
    )

    /// FNDDS 2021–2023, the newest Survey Foods release.
    public static let fdcSurvey = ReferenceSourceInfo.File(
        dataset: .fdcSurvey,
        version: "October 2024",
        url: "https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_survey_food_json_2024-10-31.zip",
        sha256: "dfb06ae7ddc397ccd570b91c14b75438ab2ba39f64f22d321f61d4a52a77f3eb"
    )

    public static let cnf = ReferenceSourceInfo.File(
        dataset: .cnf,
        version: "2026",
        url: "https://open.canada.ca/data/dataset/1b6139bd-ed7e-4043-bc28-ff00e10f3109/resource/019f2a90-e3a9-489d-b6e1-f74f4ba1d006/download/cnf_fcen_all-files-data_2026.zip",
        sha256: "f5faad8977ee6bbdd9d69c8649077cacd87d8658ad200509a4047db1e29edcdd"
    )

    public static let cofid = ReferenceSourceInfo.File(
        dataset: .cofid,
        version: "2021",
        url: "https://assets.publishing.service.gov.uk/media/60538b91e90e07527df82ae4/McCance_Widdowsons_Composition_of_Foods_Integrated_Dataset_2021..xlsx",
        sha256: "436e9445ef2adb2a75f3d7edd51302de3adad25385f9795fc94ba58bd030e97d"
    )

    /// Open Food Facts' Parquet dump on Hugging Face, pinned to a dataset
    /// commit so the URL is a fixed snapshot. To re-pin, take the latest
    /// commit from https://huggingface.co/api/datasets/openfoodfacts/product-database/commits/main
    /// and the `food.parquet` LFS oid (its SHA-256) from
    /// https://huggingface.co/api/datasets/openfoodfacts/product-database/tree/<commit>,
    /// then update `version`, `url` and `sha256` here and in `openFoodFacts`.
    public static let openFoodFactsCanada = BarcodeSourceInfo.File(
        version: "2026-12-04",
        url: "https://huggingface.co/datasets/openfoodfacts/product-database/resolve/30a64a12701e4fe5567d256d6d5343e41ad34449/food.parquet",
        sha256: "c9176cf4488efcac3011206febb7938d02966df8ae403b0455b24011ca14bef6"
    )

    /// The credit for the bundled barcode file (`Barcodes-CA.bin`). The
    /// database is under the ODbL and its contents under the DbCL; product
    /// images (CC BY-SA) are never bundled.
    public static let openFoodFacts = BarcodeSourceInfo(
        id: "openFoodFacts",
        name: "Open Food Facts",
        publisher: "Open Food Facts contributors",
        version: openFoodFactsCanada.version,
        homepage: "https://world.openfoodfacts.org",
        licenceName: "Open Database License (ODbL) 1.0",
        licenceURL: "https://opendatacommons.org/licenses/odbl/1-0/",
        contentsLicenceName: "Database Contents License (DbCL) 1.0",
        contentsLicenceURL: "https://opendatacommons.org/licenses/dbcl/1-0/",
        attribution: "Contains information from Open Food Facts (https://world.openfoodfacts.org), made available under the Open Database License (ODbL) 1.0.",
        endorsement: "Not endorsed by Open Food Facts. Values are entered by volunteers and may be incomplete or out of date.",
        terms: "The app bundles a subset of Open Food Facts: the eligible products sold in Canada that were scanned at least once. That subset is itself available under the ODbL 1.0 at https://github.com/deviantintegral/healthtracker/blob/main/Packages/HealthCore/Sources/HealthCoreReferenceData/Resources/Barcodes-CA.bin.",
        files: [openFoodFactsCanada]
    )

    /// FoodData Central's Branded Foods CSV download, for the bundled US
    /// barcode file (`Barcodes-US.bin`).
    public static let fdcBrandedFile = BarcodeSourceInfo.File(
        version: "October 2026",
        url: "https://fdc.nal.usda.gov/fdc-datasets/FoodData_Central_branded_food_csv_2026-10-29.zip",
        sha256: "8083c1ee3d64d34b2ce5339bfca691b5c46cc675e51a938a64cb7c7eb9eab5e5"
    )

    /// The credit for the bundled US barcode file. FoodData Central's
    /// licensing statement covers Branded Foods with the rest: public
    /// domain, CC0 1.0, with a request to be listed as the source.
    public static let fdcBranded = BarcodeSourceInfo(
        id: "fdcBranded",
        name: "FoodData Central Branded Foods",
        publisher: "U.S. Department of Agriculture, Agricultural Research Service",
        version: fdcBrandedFile.version,
        homepage: "https://fdc.nal.usda.gov/",
        licenceName: "CC0 1.0 Universal (public domain)",
        licenceURL: "https://creativecommons.org/publicdomain/zero/1.0/",
        attribution: "Source: USDA FoodData Central: Branded Foods. U.S. Department of Agriculture, Agricultural Research Service, Beltsville Human Nutrition Research Center. FoodData Central. Available from https://fdc.nal.usda.gov/.",
        endorsement: "Not endorsed by the U.S. Department of Agriculture. Values come from food manufacturers' labels and may be incomplete or out of date.",
        terms: "The app bundles every Branded Foods product with a valid UPC or EAN barcode: one row per barcode, the most recently published.",
        files: [fdcBrandedFile]
    )

    /// The credits, in the order the app lists them: the Canadian Nutrient
    /// File first, then USDA, then CoFID.
    public static let sources: [ReferenceSourceInfo] = [
        ReferenceSourceInfo(
            id: .cnf,
            name: "Canadian Nutrient File",
            publisher: "Health Canada",
            version: "2026",
            homepage: "https://open.canada.ca/data/en/dataset/1b6139bd-ed7e-4043-bc28-ff00e10f3109",
            citation: "Canadian Nutrient File, Health Canada, 2026",
            licenceName: "Open Government Licence – Canada 2.0",
            licenceURL: "https://open.canada.ca/en/open-government-licence-canada",
            attribution: "Contains information licensed under the Open Government Licence – Canada.",
            endorsement: "This reproduction is not an official version of the Canadian Nutrient File, and was not made in affiliation with or with the endorsement of Health Canada.",
            terms: "The Canadian Nutrient File is provided \"as is\" without warranty or condition of any kind. It is intended as a reference tool only and not as medical advice. Nutrient values are shown as published, per 100 g or per serving.",
            files: [cnf]
        ),
        ReferenceSourceInfo(
            id: .fdc,
            name: "FoodData Central",
            publisher: "U.S. Department of Agriculture, Agricultural Research Service",
            version: "Foundation Foods October 2026; SR Legacy April 2018; Survey (FNDDS) October 2024",
            homepage: "https://fdc.nal.usda.gov/",
            citation: "U.S. Department of Agriculture, Agricultural Research Service, Beltsville Human Nutrition Research Center. FoodData Central. Available from https://fdc.nal.usda.gov/.",
            licenceName: "CC0 1.0 Universal (public domain)",
            licenceURL: "https://creativecommons.org/publicdomain/zero/1.0/",
            attribution: "Source: USDA FoodData Central: Foundation Foods, SR Legacy and Survey (FNDDS).",
            endorsement: "Not endorsed by the U.S. Department of Agriculture.",
            files: [fdcFoundation, fdcSRLegacy, fdcSurvey]
        ),
        ReferenceSourceInfo(
            id: .cofid,
            name: "Composition of Foods Integrated Dataset (CoFID)",
            publisher: "Public Health England",
            version: "2021",
            homepage: "https://www.gov.uk/government/publications/composition-of-foods-integrated-dataset-cofid",
            citation: "Public Health England (2021). McCance and Widdowson's The Composition of Foods Integrated Dataset 2021.",
            licenceName: "Open Government Licence v3.0",
            licenceURL: "https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/",
            attribution: "Contains public sector information licensed under the Open Government Licence v3.0.",
            endorsement: "Not endorsed by Public Health England or the UK Government, and not an official version of CoFID. Trace amounts are shown as 0.",
            terms: "UK figures exclude fibre from carbohydrate.",
            files: [cofid]
        ),
    ]
}
