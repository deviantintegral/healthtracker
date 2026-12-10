import HealthStore
import SwiftUI

/// The My Goals pane: the profile, the weight goal and its result, then the
/// calorie goal and its history, in the order the numbers flow.
struct MyGoalsSettingsView: View {
    /// Loaded by the Weight Goal section; the Daily Goal warnings read it too.
    @State private var weightGoalStatus: WeightGoalStatus?

    var body: some View {
        Form {
            ProfileSettingsSection()
            WeightGoalSettingsSection(status: $weightGoalStatus)
            WeightGoalResultSection(status: weightGoalStatus)
            GoalSettingsSection(status: weightGoalStatus)
        }
    }
}
