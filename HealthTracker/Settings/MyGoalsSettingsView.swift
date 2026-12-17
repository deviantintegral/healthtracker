import HealthStore
import SwiftUI

/// The My Goals pane: the daily calorie goal first, where Today's goal and
/// Set a Goal land, then the weight goal and its result, the profile behind
/// the estimate, and the calorie goal's history.
struct MyGoalsSettingsView: View {
    /// Loaded by the Weight Goal section; the Daily Goal warnings read it too.
    @State private var weightGoalStatus: WeightGoalStatus?

    var body: some View {
        Form {
            GoalSettingsSection(status: weightGoalStatus)
            WeightGoalSettingsSection(status: $weightGoalStatus)
            WeightGoalResultSection(status: weightGoalStatus)
            ProfileSettingsSection()
            GoalHistorySection()
        }
    }
}
