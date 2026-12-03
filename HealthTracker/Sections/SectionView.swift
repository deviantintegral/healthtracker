import SwiftUI

/// The content for a section, shared by the iOS tabs and the macOS detail.
struct SectionView: View {
    let section: AppSection

    var body: some View {
        switch section {
        case .today:
            TodayView()
        case .log:
            LogView()
        case .foods:
            FoodsView()
        case .weight:
            WeightView()
        }
    }
}
