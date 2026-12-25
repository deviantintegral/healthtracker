import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// Log… in Foods: logs one of the user's foods or recipes to today, as an
/// amount and a meal. It goes into today's latest meal of that type, or a new
/// one (HealthCore's `SpokenLogTarget`, as for Siri). Another day is the
/// Log's job.
struct LogFoodSheet: View {
    let food: Food
    /// The presenting window's undo manager, which records the log. A
    /// sheet's own may not be its window's on macOS.
    let undoManager: UndoManager?
    /// Closes the sheet once the food is logged, with the Undo banner's
    /// offer (iOS).
    let onLogged: (UndoOffer?) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var mealType = MealType.default(forHour: Calendar.current.component(.hour, from: .now))
    @State private var logFailed = false

    var body: some View {
        NavigationStack {
            AmountForm(
                title: food.name,
                brand: food.brand,
                basis: food.labelBasis,
                servings: food.servingSizes,
                labelNutrients: food.nutrients,
                initial: food.suggestedAmount,
                confirmTitle: "Log",
                leading: AnyView(MealTypePicker(selection: $mealType, identifier: "log-food-meal")),
                onSave: log
            )
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .accessibilityIdentifier("log-food-cancel")
                }
            }
        }
        .alert("Couldn’t Log This Food", isPresented: $logFailed) {
            Button("OK") {}
        } message: {
            Text("Try again.")
        }
        // Log is a toolbar button; see `observes(_:)`.
        .observes(logFailed)
        #if os(macOS)
        .frame(minWidth: 380, minHeight: 320)
        #endif
    }

    /// Logs `amount` as one undoable change, or says it couldn't and stays
    /// open.
    private func log(_ amount: EntryAmount) {
        let entry = modelContext.edit(undoManager: undoManager) { () -> FoodEntry? in
            // Deleted in another window meanwhile, or re-created by its undo.
            guard let food = modelContext.liveModel(food.persistentModelID, as: Food.self),
                  let target = try? Meal.spokenTarget(meal: mealType, day: nil, in: modelContext)
            else { return nil }
            return try? FoodEntry.log([SpokenLogItem(food: food, amount: amount)], into: target, in: modelContext).entries.first
        }
        guard let entry else {
            logFailed = true
            return
        }
        // Names the undo ("Undo Log Food") on macOS too.
        onLogged(UndoOffer.after(
            actionName: String(localized: "Log Food"),
            message: String(localized: "Logged \(entry.name) to \(mealType.name)"),
            undoManager: undoManager,
            systemImage: "checkmark.circle.fill"
        ))
    }
}

/// Food > Log… for the focused window's one selected food or recipe.
///
/// It compares equal by `id` (the food), not by its closure, as
/// `QuickLookPhotoAction` does: a focused value that never compares equal to
/// the last one re-renders the window on every update.
struct LogFoodAction: Equatable {
    let id: PersistentIdentifier
    let perform: () -> Void

    static func == (lhs: LogFoodAction, rhs: LogFoodAction) -> Bool {
        lhs.id == rhs.id
    }
}

extension FocusedValues {
    /// Set by a window's Foods while one food is selected (or its details
    /// are pushed) and no sheet is open.
    @Entry var logFood: LogFoodAction?
}
