/// What a column of a menu's nutrition table holds.
public enum MenuColumnRole: Codable, Hashable, Sendable {
    case itemName
    case servingSize
    case nutrient(Nutrient)
    /// A percent daily value column; the app doesn't store these.
    case percentDailyValue
    /// Allergen marks, points and anything else the app doesn't read.
    case notUsed
}
