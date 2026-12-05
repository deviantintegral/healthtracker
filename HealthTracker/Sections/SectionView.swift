import HealthCore
import SwiftUI

/// The content for a section, shared by the iOS tabs and the macOS detail.
struct SectionView: View {
    let section: AppSection
    /// A File menu request, handled by the section that owns the item.
    @Binding var newItem: NewItem?
    /// A name Siri asked to open New Food with, handled by Foods.
    @Binding var newFoodName: String?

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
        case .log:
            LogView(newItem: $newItem)
        case .foods:
            FoodsView(newItem: $newItem, newFoodName: $newFoodName)
        case .weight:
            WeightView(newItem: $newItem)
        case .trends:
            TrendsView(today: today, newItem: $newItem)
        }
    }
}
