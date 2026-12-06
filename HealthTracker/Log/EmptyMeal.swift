import Foundation
import HealthCore
import HealthStore
import SwiftData

/// A meal the Log shows but hasn't stored: the empty meal for a type the
/// day hasn't logged, or an extra one added with +. It's UI state only. A
/// `Meal` is inserted together with its first food (`EntryForm`), and the
/// rules for which empty meals show and when they happen are HealthCore's
/// `EmptyMeals`.
struct EmptyMeal: Identifiable, Hashable {
    enum ID: Hashable {
        /// The day's empty meal for a type it hasn't logged, worked out on
        /// each render.
        case slot(MealType)
        /// Added with + or changed with Edit Meal…, kept in the Log's
        /// state until the day changes.
        case added(UUID)
    }

    let id: ID
    let day: LoggedDay
    var mealType: MealType
    /// A time the user set in the Meal form. Without one, the meal follows
    /// the clock on today and sits at its type's typical time otherwise.
    var fixedTime: Date?
    var note: String?

    /// The empty meal for `type` on `day`.
    static func slot(_ type: MealType, on day: LoggedDay) -> EmptyMeal {
        EmptyMeal(id: .slot(type), day: day, mealType: type)
    }

    /// An unsaved meal with the Meal form's values, keeping `id` when it
    /// replaces an added meal.
    static func added(_ draft: MealDraft, on day: LoggedDay, replacing id: ID? = nil) -> EmptyMeal {
        var newID = ID.added(UUID())
        if let id, case .added = id { newID = id }
        return EmptyMeal(id: newID, day: day, mealType: draft.mealType, fixedTime: draft.timestamp, note: draft.note)
    }

    /// Whether the shown time changes with the clock.
    var followsClock: Bool { fixedTime == nil && day == .today }

    /// The meal's time as of `now`: what the header shows, and what the
    /// saved meal gets.
    func time(now: Date = .now) -> Date {
        EmptyMeals.time(for: mealType, on: day, now: now, timeZone: .current, fixed: fixedTime)
    }
}

extension EmptyMeal {
    /// For the empty meal standing in for a missing type: a meal of that
    /// type saved since it was shown (another window, iCloud), so the day
    /// doesn't get a second one. Food added or pasted into this empty meal
    /// goes there instead. A meal added with + is always its own.
    func savedMeal(in context: ModelContext) -> Meal? {
        guard case .slot = id, let meals = try? Meal.on(day, in: context) else { return nil }
        let id = EmptyMeals.savedMeal(
            for: mealType,
            among: meals.map { (id: $0.persistentModelID, type: $0.mealType, time: $0.timestamp) }
        )
        return meals.first { $0.persistentModelID == id }
    }
}

/// The Meal form's values for a meal that isn't stored yet.
struct MealDraft: Equatable {
    let timestamp: Date
    let mealType: MealType
    let note: String?
}
