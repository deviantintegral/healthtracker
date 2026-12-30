import Foundation

/// A field of a scanned food that the review form can highlight.
public enum LabelField: Hashable, Sendable {
    case name
    case brand
    case basis
    case servingWeight
    case nutrient(Nutrient)
    /// The nutrition table as a whole, for rows that matched no nutrient.
    case nutrients

    /// A stable string key, also used by the model to report uncertain
    /// fields: "name", "brand", "basis", "servingWeight", "nutrients", or a
    /// `Nutrient` raw value.
    public var key: String {
        switch self {
        case .name: "name"
        case .brand: "brand"
        case .basis: "basis"
        case .servingWeight: "servingWeight"
        case .nutrients: "nutrients"
        case .nutrient(let nutrient): nutrient.rawValue
        }
    }

    public init?(key: String) {
        switch key {
        case "name": self = .name
        case "brand": self = .brand
        case "basis": self = .basis
        case "servingWeight", "servingSize": self = .servingWeight
        case "nutrients": self = .nutrients
        default:
            guard let nutrient = Nutrient(rawValue: key) else { return nil }
            self = .nutrient(nutrient)
        }
    }
}

/// Why a field should be checked against the label before saving.
public struct LabelFlag: Hashable, Sendable {
    public enum Reason: Hashable, Sendable {
        /// Energy differs from 4/4/9 kcal per gram of carbohydrate, protein and fat.
        case energyMismatch(stated: Double, computed: Double)
        /// More than the nutrient it is part of, such as sugars above carbohydrate.
        case exceedsParent(Nutrient)
        /// Impossible per 100 g, such as more than 100 g of fat.
        case implausible
        case missingServingWeight
        case missing
        case unmappedRow(String)
        /// The model said it wasn't sure.
        case modelUncertain
        /// The label's text states another value than the model read; the
        /// draft has the text's. In the nutrient's unit (`Nutrient.unit`).
        case replacedFromText(read: Double, stated: Double)
        /// The model read no value; the draft has the label's text's.
        case filledFromText
        /// The model's value has no clear row in the label's text, though
        /// the text confirms others.
        case unconfirmed
        /// Words of the name or brand that the photos' text doesn't have,
        /// as the field writes them (`PackageText`).
        case notOnPackage([String])
        /// The brand is a well-known one without its spaces; the value is the
        /// brand with them (`BrandChecks`).
        case joinedBrand(String)
        /// The brand, and any name with it, is a claim the package makes,
        /// such as "Family Recipe" (`BrandChecks`).
        case claim(String)

        /// The value was taken from the label's text, so the flag is
        /// expected even when the value is right.
        public var isCorrection: Bool {
            switch self {
            case .replacedFromText, .filledFromText: true
            case .energyMismatch, .exceedsParent, .implausible, .missingServingWeight, .missing,
                 .unmappedRow, .modelUncertain, .unconfirmed,
                 .notOnPackage, .joinedBrand, .claim: false
            }
        }
    }

    public var field: LabelField
    public var reason: Reason

    public init(field: LabelField, reason: Reason) {
        self.field = field
        self.reason = reason
    }

    /// A short English explanation for the review form, with energy in the
    /// user's unit (`energyUnit`), formatted for `locale`.
    public func message(energyUnit: EnergyUnit, locale: Locale = .autoupdatingCurrent) -> String {
        func energy(_ kilocalories: Double) -> String {
            let value = energyUnit.value(fromKilocalories: kilocalories)
            return "\(value.formatted(.number.precision(.fractionLength(0)).locale(locale))) \(energyUnit.rawValue)"
        }
        // In the field's unit, with the food form's decimal places.
        func amount(_ value: Double) -> String {
            guard case .nutrient(let nutrient) = field, nutrient != .energy else { return energy(value) }
            return "\(value.formatted(.number.precision(.fractionLength(0...2)).locale(locale))) \(nutrient.unit.rawValue)"
        }
        return switch reason {
        case .energyMismatch(let stated, let computed):
            "\(energy(stated)) doesn’t match the \(energy(computed)) its carbohydrate, protein and fat suggest."
        case .exceedsParent(let parent):
            "More than \(parent.name), which includes it."
        case .implausible:
            "Too high for a food: check the amount and unit."
        case .missingServingWeight:
            "No serving weight or volume was found, so this food can only be logged in servings."
        case .missing:
            "Not found on the label."
        case .unmappedRow(let name):
            "\"\(name)\" wasn’t recognised as a nutrient and was left out."
        case .modelUncertain:
            "The scan wasn’t sure about this value."
        case .replacedFromText(let read, let stated):
            "The label’s text says \(amount(stated)); the scan read \(amount(read))."
        case .filledFromText:
            "Read from the label’s text."
        case .unconfirmed:
            "The label’s text didn’t confirm this value."
        case .notOnPackage(let words):
            Self.notFound(words)
        case .joinedBrand(let spaced):
            "This may be “\(spaced)”, read without its spaces."
        case .claim(let phrase):
            "“\(phrase)” is usually a claim on the package, not a brand or a product’s name."
        }
    }

    private static func notFound(_ words: [String]) -> String {
        let quoted = words.map { "“\($0)”" }
        guard let last = quoted.last, quoted.count > 1 else {
            return "\(quoted.first ?? "") wasn’t found in the photos’ text."
        }
        return "\(quoted.dropLast().joined(separator: ", ")) and \(last) weren’t found in the photos’ text."
    }
}

extension LabelField {
    private static let nutrientOrder = FoodFormNutrients.alwaysShown + FoodFormNutrients.more

    /// Position in the review form: name, brand, basis, serving weight, the
    /// nutrition table, then nutrients as the form lays them out
    /// (`FoodFormNutrients`).
    fileprivate var formOrder: Int {
        switch self {
        case .name: -5
        case .brand: -4
        case .basis: -3
        case .servingWeight: -2
        case .nutrients: -1
        case .nutrient(let nutrient): Self.nutrientOrder.firstIndex(of: nutrient) ?? Self.nutrientOrder.count
        }
    }
}

extension Sequence where Element == LabelFlag {
    /// The distinct fields these flags point at, in the review form's
    /// order. Two flags on Energy are one entry, so the "values to check"
    /// summary counts fields rather than messages. The table-wide
    /// `.nutrients` flag is its own entry.
    public var flaggedFields: [LabelField] {
        Set(map(\.field)).sorted { $0.formOrder < $1.formOrder }
    }
}

extension LabelDraft {
    /// The distinct flagged fields in form order (see `LabelFlag`'s
    /// `flaggedFields`).
    public var flaggedFields: [LabelField] { flags.flaggedFields }
}

/// A scanned food ready for review: its values and the fields to check.
public struct LabelDraft: Equatable, Codable, Sendable {
    public var label: NormalizedLabel
    public var flags: [LabelFlag]

    public init(label: NormalizedLabel, flags: [LabelFlag]) {
        self.label = label
        self.flags = flags
    }

    public func flags(for field: LabelField) -> [LabelFlag] {
        flags.filter { $0.field == field }
    }
}

/// Normalises a model's reading and checks it.
public enum LabelDraftBuilder {
    /// - Parameters:
    ///   - scanned: the model's reading.
    ///   - front: the front photo's OCR text. With it, words of the name and
    ///     brand that neither photo's text has are flagged (`PackageText`).
    ///   - panel: the panel photo's OCR text, to check the nutrient values
    ///     against (`LabelCrossCheck`). Without it, or when it is empty, the
    ///     nutrient values are the model's alone.
    public static func build(
        from scanned: ScannedLabel, front: RecognizedPage? = nil, panel: RecognizedPage? = nil
    ) -> LabelDraft {
        var label = LabelNormalizer.normalize(scanned)
        var flags: [LabelFlag] = []
        // `isEmpty` doesn't look at the lines, which the rows can come from.
        if let panel, !panel.isEmpty || !panel.prominentLines.isEmpty {
            (label.nutrients, flags) = LabelCrossCheck.check(label.nutrients, against: panel)
        }
        // The name and brand are printed on the front, so without its text
        // there is nothing to judge them by. They are never changed.
        if let front, !front.isEmpty || !front.prominentLines.isEmpty {
            let text = PackageText([front] + (panel.map { [$0] } ?? []))
            for (field, value) in [(LabelField.name, label.name), (.brand, label.brand ?? "")] {
                let missing = text.missingWords(in: value)
                if !missing.isEmpty {
                    flags.append(LabelFlag(field: field, reason: .notOnPackage(missing)))
                }
            }
        }
        flags += BrandChecks.check(label)
        // The other checks judge the final values.
        return LabelDraft(label: label, flags: flags + LabelChecker.check(label))
    }
}

/// Deterministic consistency and plausibility checks. They never change a
/// value; they only point the user at fields worth checking.
/// (`LabelCrossCheck`, which runs first, does change values.)
public enum LabelChecker {
    /// Labels round each value, so sums may be off by this much.
    static let roundingGrams = 0.5

    /// Parent nutrients and the parts they include.
    static let parts: [(part: [Nutrient], parent: Nutrient)] = [
        ([.totalSugars], .totalCarbohydrate),
        ([.dietaryFiber], .totalCarbohydrate),
        ([.addedSugars], .totalSugars),
        ([.saturatedFat, .transFat], .totalFat),
    ]

    public static func check(_ label: NormalizedLabel) -> [LabelFlag] {
        var flags: [LabelFlag] = []
        let values = label.nutrients

        if label.name.isEmpty {
            flags.append(LabelFlag(field: .name, reason: .missing))
        }
        switch label.basis {
        case nil:
            flags.append(LabelFlag(field: .basis, reason: .missing))
        case .serving(let serving)? where serving.grams == nil && serving.milliliters == nil:
            flags.append(LabelFlag(field: .servingWeight, reason: .missingServingWeight))
        default:
            break
        }

        // Energy against 4/4/9 kcal per gram. Fibre (about 2 kcal/g), sugar
        // alcohols and alcohol (7 kcal/g) skew the estimate, and labels
        // round, so only a large difference is flagged.
        if let energy = values[.energy], let carbohydrate = values[.totalCarbohydrate],
           let protein = values[.protein], let fat = values[.totalFat] {
            let computed = 4 * carbohydrate + 4 * protein + 9 * fat
            if abs(energy - computed) > max(20, 0.2 * energy) {
                flags.append(LabelFlag(field: .nutrient(.energy), reason: .energyMismatch(stated: energy, computed: computed)))
            }
        }

        for (part, parent) in parts {
            guard let parentAmount = values[parent] else { continue }
            let known = part.compactMap { values[$0] }
            if !known.isEmpty, known.reduce(0, +) > parentAmount + roundingGrams {
                flags.append(LabelFlag(field: .nutrient(part[0]), reason: .exceedsParent(parent)))
            }
        }

        if let factor = per100GramsFactor(label.basis) {
            for nutrient in values.knownNutrients {
                let per100 = values[nutrient]! * factor
                let limit: Double = switch nutrient.unit {
                case .kilocalories: 900 // pure fat
                case .grams: 100
                case .milligrams: 100_000
                case .micrograms: 100_000_000
                }
                if per100 > limit {
                    flags.append(LabelFlag(field: .nutrient(nutrient), reason: .implausible))
                }
            }
        }

        flags += label.unmappedRows.map { LabelFlag(field: .nutrients, reason: .unmappedRow($0)) }
        flags += label.uncertainFields.compactMap(LabelField.init(key:)).map { LabelFlag(field: $0, reason: .modelUncertain) }
        return flags
    }

    /// Multiplies label values into per-100 g values, when the weight is known.
    private static func per100GramsFactor(_ basis: LabelBasis?) -> Double? {
        switch basis {
        case .per100Grams?: 1
        case .serving(let serving)?: serving.grams.flatMap { $0 > 0 ? 100 / $0 : nil }
        default: nil
        }
    }
}
