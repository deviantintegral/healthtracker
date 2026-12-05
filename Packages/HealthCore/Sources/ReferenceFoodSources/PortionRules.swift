import Foundation
import HealthCore

/// Which of a source row's portions become servings. Every row ships; this
/// only drops portion names that mean nothing to a person.
public enum PortionRules {
    /// Portions that add nothing over entering grams: reference amounts
    /// (RACC, NLEA serving) and 100 g.
    public static func isDroppedPortion(name: String) -> Bool {
        let words = SearchText.words(in: name)
        if words.contains("racc") || words.contains("nlea") { return true }
        return words == ["100", "g"] || words == ["100g"] || words == ["1", "100", "g"] || words == ["100", "grams"]
    }
}
