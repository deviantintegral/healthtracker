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
        /// state until the day changes or its first food stores it.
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

extension EmptyMeal {
    /// The time and note the stored meal gets when a food moved with the
    /// logged-food editor fills this meal (`FoodEntry.move(…filling:…)`).
    var values: UnsavedMealValues { UnsavedMealValues(time: time(), note: note) }
}

/// The Log window's unsaved meals (added with + or changed with Edit
/// Meal…), for the logged-food editor's Meal and Date fields. They're
/// window state the store can't see, so the Log passes them in, as Move To
/// gets them: a food moved to a day and type whose only meal is an unsaved
/// one fills it, rather than storing a second meal beside it (issue #354).
struct UnsavedMeals {
    /// The unsaved meal a food moved to that day and type would fill
    /// (HealthCore's `EmptyMeals.unsavedMeal`), if the window has one.
    var meal: (LoggedDay, MealType) -> EmptyMeal? = { _, _ in nil }
    /// Called once a moved food stored that meal, so the Log stops
    /// showing it as unsaved.
    var filled: (EmptyMeal) -> Void = { _ in }

    /// Moves `entry` to `type` on `day` (`FoodEntry.move`), filling the
    /// window's unsaved meal of that type when the day has no saved one.
    /// Returns the entry's meal afterwards, and the unsaved meal it
    /// filled: pass that to `filled` after the edit. Callers wrap it in
    /// `ModelContext.edit(undoManager:_:)`.
    func move(_ entry: FoodEntry, toDay day: LoggedDay, mealType type: MealType, in context: ModelContext) -> (meal: Meal?, filled: EmptyMeal?) {
        let unsaved = meal(day, type)
        guard let move = try? FoodEntry.move(entry, toDay: day, mealType: type, filling: unsaved?.values, in: context) else {
            return (nil, nil)
        }
        return (move.meal, move.filledUnsavedMeal ? unsaved : nil)
    }
}

/// The Meal form's values for a meal that isn't stored yet.
struct MealDraft: Equatable {
    let timestamp: Date
    let mealType: MealType
    let note: String?
}
