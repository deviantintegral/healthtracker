import Foundation

/// The name a recipe made from a meal starts with.
public enum MealRecipeName {
    /// The meal's note when it has one, else "Lunch, 6 Dec". The year is added
    /// only when the meal is not in `now`'s year (in `timeZone`), so recent
    /// names stay short but old ones stay unambiguous.
    public static func defaultName(
        note: String?,
        mealType: MealType,
        date: Date,
        timeZone: TimeZone,
        now: Date = .now,
        locale: Locale = .current
    ) -> String {
        if let note = note?.trimmingCharacters(in: .whitespacesAndNewlines), !note.isEmpty {
            return note
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: now)
        var style = Date.FormatStyle(locale: locale, timeZone: timeZone).day().month(.abbreviated)
        if !sameYear {
            style = style.year()
        }
        return "\(mealType.name), \(date.formatted(style))"
    }
}

/// Rules for the optional on-device recipe name suggestion. The model call
/// lives in LabelScanning; what goes in, what comes out and when the answer
/// may be used live here so they are tested on Linux.
public enum RecipeNameSuggestion {
    /// The most food names sent to the model, to keep the prompt small.
    public static let maxFoods = 12
    /// The longest name accepted; a longer answer is treated as unusable.
    public static let maxLength = 60
    /// How long to wait for the model before keeping the default name.
    public static let timeout: Duration = .seconds(5)

    /// The food names to send: in order, trimmed, without blanks or
    /// case-insensitive repeats, at most `maxFoods`.
    public static func input(_ foodNames: [String]) -> [String] {
        var seen = Set<String>()
        var result: [String] = []
        for name in foodNames {
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, seen.insert(trimmed.lowercased()).inserted else { continue }
            result.append(trimmed)
            if result.count == maxFoods { break }
        }
        return result
    }

    /// A usable name from the model's answer: the first non-empty line, without
    /// surrounding quotes or a trailing full stop. `nil` when nothing is left
    /// or the result is longer than `maxLength`.
    public static func clean(_ answer: String?) -> String? {
        guard let answer else { return nil }
        let quotes = CharacterSet(charactersIn: "\"'\u{201C}\u{201D}\u{2018}\u{2019}")
        let line = answer
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty } ?? ""
        var name = line.trimmingCharacters(in: quotes.union(.whitespaces))
        if name.hasSuffix(".") {
            name.removeLast()
        }
        name = name.trimmingCharacters(in: quotes.union(.whitespaces))
        guard !name.isEmpty, name.count <= maxLength else { return nil }
        return name
    }

    /// The name to put in the field: the cleaned suggestion, but only while the
    /// field still holds the default name, so a suggestion never overwrites
    /// what the user has typed.
    public static func replacement(for answer: String?, current: String, defaultName: String) -> String? {
        guard current == defaultName else { return nil }
        return clean(answer)
    }
}
