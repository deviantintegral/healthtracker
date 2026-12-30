import HealthStore
import SwiftUI

/// The My Goals pane: the daily calorie goal first, where Today's goal and
/// Set a Goal land, then the weight goal and its result, the profile behind
/// the estimate, the protein and sodium goals, and the two histories.
struct MyGoalsSettingsView: View {
    /// Loaded by the Weight Goal section; the Daily Goal warnings read it too.
    @State private var weightGoalStatus: WeightGoalStatus?
    /// The Undo banner after a Clear button (iOS).
    @State private var undoOffer: UndoOffer?
    @Environment(\.undoManager) private var undoManager

    var body: some View {
        Form {
            GoalSettingsSection(status: weightGoalStatus)
            WeightGoalSettingsSection(status: $weightGoalStatus) { undoOffer = $0 }
            WeightGoalResultSection(status: weightGoalStatus)
            ProfileSettingsSection()
            NutrientGoalSettingsSection { undoOffer = $0 }
            GoalHistorySection()
            NutrientGoalHistorySection()
        }
        .undoBanner($undoOffer, undoManager: undoManager)
    }
}
