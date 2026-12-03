import Combine
import HealthCore
import SwiftUI

/// The content for a section, shared by the iOS tabs and the macOS detail.
struct SectionView: View {
    let section: AppSection
    /// A File menu request, handled by the section that owns the item.
    @Binding var newItem: NewItem?

    /// Today rebuilds its queries when the date changes, for a window left
    /// open past midnight.
    @State private var today = LoggedDay.today

    var body: some View {
        switch section {
        case .today:
            TodayView(day: today)
                .id(today)
                .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
                    today = .today
                }
        case .log:
            LogView(newItem: $newItem)
        case .foods:
            FoodsView(newItem: $newItem)
        case .weight:
            WeightView(newItem: $newItem)
        }
    }
}
