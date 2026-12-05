import Foundation

/// How much the user likes a recipe: whole stars from 1 to 5, or unrated
/// (`nil`). Only recipes are rated.
public enum RecipeRating {
    /// The valid star counts.
    public static let range = 1...5

    /// The rating to store or show: `value` when it is in `range`, otherwise
    /// unrated. A value from a newer app version or a damaged backup that
    /// falls outside the range reads as unrated rather than failing.
    public static func normalized(_ value: Int?) -> Int? {
        guard let value, range.contains(value) else { return nil }
        return value
    }

    /// The rating after the user taps the star for `stars`: that many stars,
    /// or unrated when it is already the rating, so the same star clears it.
    public static func tapping(_ stars: Int, current: Int?) -> Int? {
        let current = normalized(current)
        guard let stars = normalized(stars) else { return current }
        return stars == current ? nil : stars
    }

    /// One star more, as VoiceOver's increment gives it: unrated becomes 1,
    /// and 5 stays 5.
    public static func incremented(_ current: Int?) -> Int? {
        guard let current = normalized(current) else { return range.lowerBound }
        return min(current + 1, range.upperBound)
    }

    /// One star less, as VoiceOver's decrement gives it: 1 becomes unrated,
    /// and unrated stays unrated.
    public static func decremented(_ current: Int?) -> Int? {
        guard let current = normalized(current) else { return nil }
        return normalized(current - 1)
    }
}
