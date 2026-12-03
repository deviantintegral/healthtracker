import SwiftUI

/// The content for a section, shared by the iOS tabs and the macOS detail.
struct SectionView: View {
    let section: AppSection

    var body: some View {
        switch section {
        case .foods:
            FoodsView()
        case .log:
            LogView()
        case .today, .weight:
            SectionPlaceholderView(section: section)
        }
    }
}
