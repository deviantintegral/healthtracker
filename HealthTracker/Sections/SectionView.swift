import HealthCore
import SwiftUI

/// The content for a section, shared by the iOS tabs and the macOS detail.
struct SectionView: View {
    let section: AppSection
    /// A File menu request, handled by the section that owns the item.
    @Binding var newItem: NewItem?
    /// A name Siri asked to open New Food with, handled by Foods.
    @Binding var newFoodName: String?
    /// A recipe file to review for import, handled by Foods.
    @Binding var openedRecipe: URL?
    /// The window's Show/Hide Inspector choice. Each section adds its own
    /// inspector (see `sectionInspector`).
    @Binding var inspectorShown: Bool

    /// Today and Trends rebuild their queries when the date changes, for a
    /// window left open past midnight.
    @State private var today = LoggedDay.today

    var body: some View {
        content
            .onDayChange { today = .today }
    }

    @ViewBuilder
    private var content: some View {
        switch section {
        case .today:
            TodayView(day: today)
                .id(today)
                .sectionInspector(isPresented: $inspectorShown) { InspectorEmptyState() }
        case .log:
            LogView(newItem: $newItem, inspectorShown: $inspectorShown)
        case .foods:
            FoodsView(newItem: $newItem, newFoodName: $newFoodName, openedRecipe: $openedRecipe)
                .sectionInspector(isPresented: $inspectorShown) { InspectorEmptyState() }
        case .weight:
            WeightView(newItem: $newItem, inspectorShown: $inspectorShown)
        case .trends:
            TrendsView(today: today, newItem: $newItem)
                .sectionInspector(isPresented: $inspectorShown) { InspectorEmptyState() }
        }
    }
}
