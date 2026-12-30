import SwiftUI
import WidgetKit

/// The iPhone, iPad and Mac app's widgets: one, Calories.
@main
struct HealthTrackerWidgets: WidgetBundle {
    var body: some Widget {
        CaloriesWidget()
    }
}
