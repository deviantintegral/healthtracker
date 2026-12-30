/// Checks a model's nutrient values against the rows the panel's OCR text
/// states clearly (`OCRNutrientRows`). A clear row's value wins; the model's
/// value is kept where the text has none. A row whose name OCR damaged can
/// only confirm the model's value. Nothing is estimated.
enum LabelCrossCheck {
    /// Floating-point noise from unit conversions ("0.1 g" and "100 mg"),
    /// not a rounding tolerance.
    private static let noise = 1e-9

    /// A label prints whole Calories and whole kilojoules, so a kilojoule
    /// row converts to a fraction of a Calorie off the printed Calories.
    /// Within this the row confirms the model's Calories. It never replaces
    /// them: a label that prints both works each out from its own factors,
    /// so the two can differ by more, and the printed Calories are right.
    private static let kilojouleRounding = 1.0

    /// The merged values and the flags that say where they came from.
    ///
    /// The missing-Calories flag is added here rather than in `LabelChecker`,
    /// so a draft built without OCR text stays as it was.
    static func check(_ model: NutrientValues, against panel: RecognizedPage) -> (nutrients: NutrientValues, flags: [LabelFlag]) {
        // The normaliser's rules, so there is one set of conversions.
        let rows = OCRNutrientRows.rows(in: panel)
        let text = LabelNormalizer.normalize(ScannedLabel(nutrients: rows)).nutrients
        // Energy the text states only in kilojoules confirms the model's
        // Calories within the rounding. Either way the model's value is kept.
        let energyInKilojoulesOnly = !rows.contains { row in
            NutrientNameMatcher.match(row.name) == .nutrient(.energy) && LabelUnit(row.unit) != .kilojoules
        }
        // Rows with a damaged name only confirm: exactly the model's value, or
        // they say nothing.
        let damaged = LabelNormalizer.normalize(ScannedLabel(nutrients: OCRNutrientRows.damagedRows(in: panel))).nutrients
        let confirmedByDamaged = Set(model.knownNutrients.filter { nutrient in
            guard text[nutrient] == nil, let value = model[nutrient], let stated = damaged[nutrient] else { return false }
            return abs(value - stated) <= noise
        })
        let confirmed = Set(model.knownNutrients.filter { nutrient in
            guard let value = model[nutrient], let stated = text[nutrient] else { return false }
            let allowed = nutrient == .energy && energyInKilojoulesOnly ? kilojouleRounding : noise
            return abs(value - stated) <= allowed
        })

        var nutrients = model
        var flags: [LabelFlag] = []
        for nutrient in Nutrient.allCases {
            var reason: LabelFlag.Reason?
            switch (text[nutrient], model[nutrient]) {
            case (let stated?, let read?):
                if confirmed.contains(nutrient) { break }
                if nutrient == .energy, energyInKilojoulesOnly {
                    reason = .unconfirmed
                } else {
                    nutrients[nutrient] = stated
                    reason = .replacedFromText(read: read, stated: stated)
                }
            case (let stated?, nil):
                nutrients[nutrient] = stated
                reason = .filledFromText
            case (nil, _?):
                if confirmedByDamaged.contains(nutrient) { break }
                // Doubtful only when the text confirms at least half of the
                // model's other values: a poorly read label confirms few, and
                // would otherwise flag every row. Damaged rows don't count.
                let others = model.knownNutrients.count - 1
                if others > 0, confirmed.count * 2 >= others {
                    reason = .unconfirmed
                }
            case (nil, nil):
                // Nearly every label states Calories.
                if nutrient == .energy { reason = .missing }
            }
            if let reason {
                flags.append(LabelFlag(field: .nutrient(nutrient), reason: reason))
            }
        }
        return (nutrients, flags)
    }
}
