import Foundation

/// How recipe names are compared, to say the user already has one and to
/// name an import so the two can be told apart.
public enum RecipeNames {
    /// The form two names are compared in: case and surrounding spaces are
    /// ignored.
    public static func comparable(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    /// `name` when no recipe in `existing` has it, else `name` followed by
    /// the lowest number from 2 that none has ("Lentil soup 2").
    public static func nextFree(_ name: String, existing: some Sequence<String>) -> String {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let taken = Set(existing.map(comparable))
        guard !name.isEmpty, taken.contains(comparable(name)) else { return name }
        var number = 2
        while taken.contains(comparable("\(name) \(number)")) { number += 1 }
        return "\(name) \(number)"
    }
}
