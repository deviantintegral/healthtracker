import Foundation

/// What the duplicate matcher knows about a food. HealthStore builds these
/// from its models; HealthCore never sees SwiftData.
public struct FoodMatchDescription: Sendable {
    public var name: String
    public var brand: String?
    public var labelBasis: LabelBasis
    public var servingSizes: [ServingSize]
    public var nutrients: NutrientValues
    /// The product's barcode as GTIN-14 digits (`GTIN.digits`), if known.
    public var barcode: String?

    public init(name: String, brand: String? = nil, labelBasis: LabelBasis, servingSizes: [ServingSize] = [], nutrients: NutrientValues, barcode: String? = nil) {
        self.name = name
        self.brand = brand
        self.labelBasis = labelBasis
        self.servingSizes = servingSizes
        self.nutrients = nutrients
        self.barcode = barcode
    }
}

/// Why a food was suggested as a duplicate, so the UI can explain it.
public struct DuplicateReasons: Equatable, Sendable {
    public enum Name: Equatable, Sendable {
        /// The same words, ignoring case, accents, punctuation and order.
        case same
        /// Mostly the same words.
        case similar
    }

    public enum Brand: Equatable, Sendable {
        /// Both have the brand (in the brand field or in the name).
        case same
        /// At least one side has no brand, so it wasn't compared.
        case notCompared
        /// The brands differ.
        case different
    }

    public enum Nutrition: Equatable, Sendable {
        /// Every compared nutrient is close; the largest relative
        /// difference is `maxDifference` (0.05 is 5%).
        case close(maxDifference: Double)
        /// Most compared nutrients are close, for example one misread value.
        case mostlyClose
        /// Clearly different nutrition.
        case different
        /// The labels can't be compared (grams against millilitres, or a
        /// per-serving label with no weight), or share too few nutrients.
        case unknown
    }

    public var name: Name
    public var brand: Brand
    public var nutrition: Nutrition
    /// Both have the same barcode. Such a food is a candidate whatever its
    /// name or nutrition.
    public var barcode: Bool

    public init(name: Name, brand: Brand, nutrition: Nutrition, barcode: Bool = false) {
        self.name = name
        self.brand = brand
        self.nutrition = nutrition
        self.barcode = barcode
    }
}

/// An existing food that is probably the same product as a draft.
public struct DuplicateCandidate<ID: Hashable & Sendable>: Sendable {
    public var id: ID
    /// Higher is more likely; candidates are at least
    /// `DuplicateMatcher.threshold`.
    public var score: Double
    public var reasons: DuplicateReasons
}

extension DuplicateCandidate: Equatable {}

/// Decides which existing foods are probably the same product as a draft,
/// for example a scanned label against foods typed in by hand.
///
/// Name similarity must pass a floor before anything else counts, so two
/// unrelated foods with similar macros never match. Brand and nutrition then
/// raise or lower the score. Deterministic: equal scores keep the order the
/// foods were passed in.
public enum DuplicateMatcher {
    /// Names less similar than this never match.
    public static let nameFloor = 0.6
    /// Candidates score at least this.
    public static let threshold = 0.8
    /// At most this many candidates are returned.
    public static let maxCandidates = 3
    /// The score of a barcode match: above any name-based score, so those
    /// candidates come first.
    public static let barcodeScore = 10.0

    /// Brand adjustments. A different brand outweighs identical names and
    /// close nutrition: two brands of plain yogurt are different foods.
    static let sameBrandBonus = 0.1
    static let differentBrandPenalty = 0.6

    /// Nutrition adjustments.
    static let closeNutritionBonus = 0.2
    static let mostlyCloseNutritionBonus = 0.05
    static let differentNutritionPenalty = 0.4

    /// Nutrients compared, per 100 g or 100 ml.
    static let comparedNutrients: [Nutrient] = [.energy, .totalFat, .totalCarbohydrate, .protein, .totalSugars, .sodium]
    /// Values within this fraction of the larger one are close. Labels
    /// round per-serving values, so a small serving converted to 100 g can
    /// be several percent off.
    static let relativeTolerance = 0.15

    /// Below this absolute difference (per 100 g or 100 ml) values are close
    /// whatever their ratio, so 0.2 g and 0.5 g of fat count as the same.
    static func absoluteFloor(for nutrient: Nutrient) -> Double {
        switch nutrient.unit {
        case .kilocalories: 10
        case .grams: 1
        case .milligrams: 20
        case .micrograms: 20
        }
    }

    /// Existing foods that are probably the same product as `draft`, best
    /// first, at most `maxCandidates`.
    public static func candidates<ID: Hashable & Sendable>(
        for draft: FoodMatchDescription,
        among foods: [(id: ID, food: FoodMatchDescription)]
    ) -> [DuplicateCandidate<ID>] {
        best(for: draft, among: foods) { _ in true }
    }

    /// The candidates New Food can say the user already has: only those with
    /// the same name. "Butter" is a candidate for "Peanut Butter", which a
    /// scan's review offers as possible, but it isn't the same food.
    public static func alreadyHave<ID: Hashable & Sendable>(
        _ draft: FoodMatchDescription,
        among foods: [(id: ID, food: FoodMatchDescription)]
    ) -> [DuplicateCandidate<ID>] {
        // Before the limit, so foods with a similar name don't crowd it out.
        best(for: draft, among: foods) { $0.name == .same }
    }

    private static func best<ID: Hashable & Sendable>(
        for draft: FoodMatchDescription,
        among foods: [(id: ID, food: FoodMatchDescription)],
        where isIncluded: (DuplicateReasons) -> Bool
    ) -> [DuplicateCandidate<ID>] {
        let scored = foods.enumerated().compactMap { index, entry -> (Int, DuplicateCandidate<ID>)? in
            guard let candidate = match(draft, entry.food, id: entry.id), isIncluded(candidate.reasons) else { return nil }
            return (index, candidate)
        }
        return scored
            .sorted { $0.1.score != $1.1.score ? $0.1.score > $1.1.score : $0.0 < $1.0 }
            .prefix(maxCandidates)
            .map(\.1)
    }

    /// `food` as a candidate for `draft`, or `nil` if it doesn't reach the
    /// threshold.
    public static func match<ID: Hashable & Sendable>(_ draft: FoodMatchDescription, _ food: FoodMatchDescription, id: ID) -> DuplicateCandidate<ID>? {
        let draftBrand = FoodNameTokens.tokens(draft.brand ?? "")
        let foodBrand = FoodNameTokens.tokens(food.brand ?? "")
        var draftName = FoodNameTokens.tokens(draft.name)
        var foodName = FoodNameTokens.tokens(food.name)

        let brand = compareBrands(draftBrand, foodBrand, draftName: draftName, foodName: foodName)
        // A brand written into the name ("General Mills Cheerios") shouldn't
        // count against a name without it ("Cheerios"). Only a whole brand is
        // removed: "Orange Juice" by Simply Orange keeps its "orange".
        for brandWords in [draftBrand, foodBrand] where !brandWords.isEmpty {
            draftName = strip(brandWords, from: draftName)
            foodName = strip(brandWords, from: foodName)
        }

        let nameSimilarity = FoodNameTokens.similarity(draftName, foodName)
        if let code = draft.barcode, !code.isEmpty, code == food.barcode {
            let reasons = DuplicateReasons(name: nameSimilarity >= 0.999 ? .same : .similar, brand: brand, nutrition: compareNutrition(draft, food), barcode: true)
            return DuplicateCandidate(id: id, score: barcodeScore, reasons: reasons)
        }
        guard nameSimilarity >= nameFloor else { return nil }

        let nutrition = compareNutrition(draft, food)
        var score = nameSimilarity
        switch brand {
        case .same: score += sameBrandBonus
        case .notCompared: break
        case .different: score -= differentBrandPenalty
        }
        switch nutrition {
        case .close: score += closeNutritionBonus
        case .mostlyClose: score += mostlyCloseNutritionBonus
        case .different: score -= differentNutritionPenalty
        case .unknown: break
        }
        guard score >= threshold else { return nil }
        let reasons = DuplicateReasons(name: nameSimilarity >= 0.999 ? .same : .similar, brand: brand, nutrition: nutrition)
        return DuplicateCandidate(id: id, score: score, reasons: reasons)
    }

    /// Removes a brand from a name that contains all of its words, unless
    /// that would leave nothing.
    private static func strip(_ words: Set<String>, from name: Set<String>) -> Set<String> {
        guard words.isSubset(of: name) else { return name }
        let stripped = name.subtracting(words)
        return stripped.isEmpty ? name : stripped
    }

    private static func compareBrands(_ draft: Set<String>, _ food: Set<String>, draftName: Set<String>, foodName: Set<String>) -> DuplicateReasons.Brand {
        switch (draft.isEmpty, food.isEmpty) {
        case (false, false):
            return FoodNameTokens.similarity(draft, food) >= nameFloor ? .same : .different
        case (false, true):
            return draft.isSubset(of: foodName) ? .same : .notCompared
        case (true, false):
            return food.isSubset(of: draftName) ? .same : .notCompared
        case (true, true):
            return .notCompared
        }
    }

    /// Compares the core nutrients per 100 g, or per 100 ml when grams
    /// don't work for both.
    static func compareNutrition(_ lhs: FoodMatchDescription, _ rhs: FoodMatchDescription) -> DuplicateReasons.Nutrition {
        guard let (_, left, right) = commonBasis(lhs, rhs) else { return .unknown }
        var compared = 0
        var close = 0
        var maxDifference = 0.0
        for nutrient in comparedNutrients {
            guard let a = left[nutrient], let b = right[nutrient] else { continue }
            compared += 1
            let difference = abs(a - b)
            let larger = max(abs(a), abs(b))
            if isClose(a, b, nutrient: nutrient) {
                close += 1
                if difference > absoluteFloor(for: nutrient), larger > 0 {
                    maxDifference = max(maxDifference, difference / larger)
                }
            }
        }
        guard compared >= 2 else { return .unknown }
        if close == compared { return .close(maxDifference: maxDifference) }
        if compared >= 4, Double(close) / Double(compared) >= 0.75 { return .mostlyClose }
        return .different
    }

    /// Whether two values of a nutrient (per 100 g or 100 ml) are within
    /// what label rounding explains.
    static func isClose(_ a: Double, _ b: Double, nutrient: Nutrient) -> Bool {
        abs(a - b) <= max(relativeTolerance * max(abs(a), abs(b)), absoluteFloor(for: nutrient))
    }

    /// Both foods' nutrients per 100 g, or per 100 ml when grams don't work
    /// for both, with the amount used.
    static func commonBasis(_ lhs: FoodMatchDescription, _ rhs: FoodMatchDescription) -> (EntryAmount, NutrientValues, NutrientValues)? {
        for amount in [EntryAmount.grams(100), .milliliters(100)] {
            if let left = try? ServingScaler.factor(for: amount, basis: lhs.labelBasis, servings: lhs.servingSizes),
               let right = try? ServingScaler.factor(for: amount, basis: rhs.labelBasis, servings: rhs.servingSizes) {
                return (amount, lhs.nutrients.scaled(by: left), rhs.nutrients.scaled(by: right))
            }
        }
        return nil
    }
}

/// Food names as sets of comparable words.
public enum FoodNameTokens {
    /// Words that don't identify a product, in English and French.
    static let fillerWords: Set<String> = [
        "a", "an", "and", "the", "of", "with", "in", "style",
        "de", "des", "du", "la", "le", "les", "et", "avec", "au", "aux", "en", "l", "d",
    ]

    /// Lowercased words without accents or punctuation, minus filler.
    /// "Greek Yogurt, Plain" and "plain greek yogurt" give the same set.
    public static func tokens(_ text: String) -> Set<String> {
        let folded = text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
        let words = folded.split { !($0.isLetter || $0.isNumber) }.map(String.init)
        return Set(words.filter { !fillerWords.contains($0) })
    }

    /// 0 to 1: the mean of the Dice coefficient and the overlap
    /// coefficient. Overlap keeps a bilingual name ("Plain Greek Yogurt /
    /// Yogourt grec nature") close to its English half; Dice keeps an extra
    /// flavour word ("Honey Nut Cheerios") from counting as identical.
    /// Long words one edit apart ("yogourt", "yogurt") count as the same,
    /// which also absorbs small misreads.
    public static func similarity(_ lhs: Set<String>, _ rhs: Set<String>) -> Double {
        guard !lhs.isEmpty, !rhs.isEmpty else { return 0 }
        let shared = Double(sharedCount(lhs, rhs))
        let dice = 2 * shared / Double(lhs.count + rhs.count)
        let overlap = shared / Double(min(lhs.count, rhs.count))
        return (dice + overlap) / 2
    }

    /// Words in common, pairing exact matches first, then near matches.
    static func sharedCount(_ lhs: Set<String>, _ rhs: Set<String>) -> Int {
        let exact = lhs.intersection(rhs)
        var left = lhs.subtracting(exact).sorted()
        var right = rhs.subtracting(exact).sorted()
        var count = exact.count
        while let word = left.popLast() {
            if let index = right.firstIndex(where: { nearlyEqual(word, $0) }) {
                right.remove(at: index)
                count += 1
            }
        }
        return count
    }

    static func nearlyEqual(_ lhs: String, _ rhs: String) -> Bool {
        guard min(lhs.count, rhs.count) >= 5, abs(lhs.count - rhs.count) <= 1 else { return false }
        return editDistance(Array(lhs), Array(rhs)) <= 1
    }

    private static func editDistance(_ a: [Character], _ b: [Character]) -> Int {
        var previous = Array(0...b.count)
        for i in 1...a.count {
            var current = [i] + Array(repeating: 0, count: b.count)
            for j in 1...b.count {
                current[j] = min(previous[j] + 1, current[j - 1] + 1, previous[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1))
            }
            previous = current
        }
        return previous[b.count]
    }
}
