import HealthCore
import SwiftUI

/// What a food search covers, made clear: the user's own foods (My Foods)
/// and the bundled Reference Foods. Shared by searches that cover both, so
/// they word it the same way.
enum FoodSearchScope {
    /// The search field's prompt.
    static var prompt: LocalizedStringKey { "Search All Foods" }

    /// The number of Reference Foods, decoded off the main thread.
    static func catalogueSize() async -> Int? {
        await ReferenceSearch.catalogue()?.foods.count
    }

    /// "Search to find any of your foods and 22,000+ Reference Foods from
    /// …", leaving the number out until it's known.
    static func footer(catalogueSize: Int?) -> String {
        if let catalogueSize {
            let count = AddFoodText.catalogueCount(catalogueSize)
            return String(localized: "Search to find any of your foods and \(count) Reference Foods from Health Canada, USDA and UK data.")
        }
        return String(localized: "Search to find any of your foods and Reference Foods from Health Canada, USDA and UK data.")
    }
}

/// The user's own foods, under "My Foods", with an optional footer.
struct MyFoodsSection<Content: View, Footer: View>: View {
    @ViewBuilder let content: () -> Content
    @ViewBuilder let footer: () -> Footer

    var body: some View {
        Section {
            content()
        } header: {
            Text("My Foods")
                .accessibilityIdentifier("my-foods-header")
        } footer: {
            footer()
        }
    }
}

extension MyFoodsSection where Footer == EmptyView {
    init(@ViewBuilder content: @escaping () -> Content) {
        self.content = content
        footer = { EmptyView() }
    }
}

/// The footer saying what a search covers, for the last section of a list
/// before the user types.
struct FoodSearchScopeFooter: View {
    let catalogueSize: Int?
    let identifier: String

    var body: some View {
        Text(FoodSearchScope.footer(catalogueSize: catalogueSize))
            .accessibilityIdentifier(identifier)
    }
}
