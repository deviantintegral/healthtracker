import SwiftUI
import WidgetKit

/// The watch app's complications: one calories widget.
@main
struct HealthTrackerWatchWidgets: WidgetBundle {
    var body: some Widget {
        CaloriesWidget()
    }
}
