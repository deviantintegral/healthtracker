import HealthStore
import SwiftUI

/// The My Goals pane: the calorie goal, the weight goal and the profile.
struct MyGoalsSettingsView: View {
    /// Loaded by the Weight Goal section; the Daily Goal warnings read it too.
    @State private var weightGoalStatus: WeightGoalStatus?

    var body: some View {
        Form {
            GoalSettingsSection(status: weightGoalStatus)
            WeightGoalSettingsSection(status: $weightGoalStatus)
            ProfileSettingsSection()
        }
    }
}
