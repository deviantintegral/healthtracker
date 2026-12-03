import SwiftUI

/// Stand-in content for a section until its feature plan fills it in.
struct SectionPlaceholderView: View {
    let section: AppSection

    var body: some View {
        ContentUnavailableView {
            Label(section.title, systemImage: section.systemImage)
        } description: {
            Text("Coming soon.")
        }
        .accessibilityIdentifier("placeholder-\(section.rawValue)")
        .navigationTitle(section.title)
    }
}

#Preview {
    NavigationStack {
        SectionPlaceholderView(section: .today)
    }
}
