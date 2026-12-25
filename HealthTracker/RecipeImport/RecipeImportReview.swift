import HealthCore
import HealthStore
import SwiftUI

/// What the recipe editor keeps of an import while the user reviews it:
/// the lines still without a food, the line each matched ingredient came
/// from, and the notice. Kept apart from the editor's own state so the
/// editor's changes stay small.
struct RecipeImportReview {
    var notice: RecipeImportNotice?
    var unmatched: [UnmatchedIngredient] = []
    /// The line each imported ingredient came from, by draft ID, for the
    /// "From …" caption.
    var lines: [UUID: String] = [:]
    /// The recipe's order of every imported line, by draft or unmatched
    /// ID, so a line resolved later goes back to its place.
    var order: [UUID: Int] = [:]

    /// The editor's starting ingredients and the review state for an
    /// import.
    static func start(_ imported: RecipeImport?) -> (ingredients: [RecipeIngredientDraft], review: RecipeImportReview) {
        guard let imported else { return ([], RecipeImportReview()) }
        var review = RecipeImportReview(notice: imported.notice)
        var ingredients: [RecipeIngredientDraft] = []
        for (position, row) in imported.rows.enumerated() {
            switch row {
            case .matched(let draft, let line):
                ingredients.append(draft)
                review.lines[draft.id] = line
                review.order[draft.id] = position
            case .unmatched(let item):
                review.unmatched.append(item)
                review.order[item.id] = position
            }
        }
        return (ingredients, review)
    }

    /// Replaces an unmatched line with the ingredient the user chose for
    /// it, at the line's place in the recipe.
    mutating func resolve(_ id: UUID, with draft: RecipeIngredientDraft, in ingredients: inout [RecipeIngredientDraft]) {
        guard let index = unmatched.firstIndex(where: { $0.id == id }) else { return }
        let item = unmatched.remove(at: index)
        let position = order[id] ?? Int.max
        let insertAt = ingredients.firstIndex { (order[$0.id] ?? Int.max) > position } ?? ingredients.count
        ingredients.insert(draft, at: insertAt)
        lines[draft.id] = item.text
        order[draft.id] = position
    }

    mutating func remove(_ id: UUID) {
        unmatched.removeAll { $0.id == id }
    }
}

/// The import's notice at the top of the editor: where the recipe came
/// from and what to check.
struct RecipeImportNoticeSection: View {
    let notice: RecipeImportNotice
    @Environment(\.openURL) private var openURL

    var body: some View {
        Section {
            Label {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(notice.messages, id: \.self) { Text($0) }
                }
            } icon: {
                Image(systemName: "square.and.arrow.down.on.square")
                    .foregroundStyle(.tint)
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("recipe-import-notice")
            #if os(iOS)
            if notice.canOpenSettings, let url = URL(string: UIApplication.openSettingsURLString) {
                Button("Open Settings") { openURL(url) }
            }
            #endif
        }
    }
}

/// Imported lines that still need a food. Each offers its suggested food in
/// one tap, the ingredient picker, and Remove.
struct UnmatchedIngredientsSection: View {
    let items: [UnmatchedIngredient]
    let use: (UnmatchedIngredient) -> Void
    let choose: (UUID) -> Void
    let remove: (UUID) -> Void
    /// Asks before removing every line.
    let removeAll: () -> Void

    var body: some View {
        Section {
            ForEach(items) { item in
                row(item)
                    .contextMenu {
                        if let suggestion = item.usableSuggestion {
                            Button(suggestion.title, systemImage: "checkmark") { use(item) }
                        }
                        Button("Choose Food…", systemImage: "magnifyingglass") { choose(item.id) }
                        Divider()
                        Button("Remove", systemImage: "trash", role: .destructive) { remove(item.id) }
                    }
            }
            .onDelete { offsets in
                for id in offsets.map({ items[$0].id }) { remove(id) }
            }
        } header: {
            HStack {
                Text("Needs a Food")
                // One line has its own Remove.
                if items.count > 1 {
                    Spacer()
                    Button("Remove All", action: removeAll)
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Remove all lines that need a food")
                        .accessibilityIdentifier("recipe-unmatched-remove-all")
                }
            }
        } footer: {
            Text("Use the suggested food, choose another, or remove the line. You can save once every line has a food.")
                .accessibilityIdentifier("recipe-unmatched-footer")
        }
    }

    private func row(_ item: UnmatchedIngredient) -> some View {
        HStack {
            Label {
                VStack(alignment: .leading, spacing: 8) {
                    Text(item.text)
                        .accessibilityLabel(Text("\(item.text). Needs a food."))
                    if let suggestion = item.usableSuggestion {
                        Button {
                            use(item)
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(suggestion.title)
                                if let amount = suggestion.amountText {
                                    // Not `.secondary`, which would dim the
                                    // button's own style: grey on the Mac.
                                    Text(amount)
                                        .font(.subheadline)
                                        .foregroundStyle(Color.secondary)
                                }
                            }
                            .multilineTextAlignment(.leading)
                            .contentShape(Rectangle())
                        }
                        .accessibilityHint(suggestion.amountText == nil ? String(localized: "Asks for the amount") : String(localized: "Adds this ingredient"))
                        .accessibilityIdentifier("recipe-unmatched-use-\(item.text)")
                    }
                    Button("Choose Food…") { choose(item.id) }
                        .accessibilityLabel(Text("Choose Food for \(item.text)"))
                        .accessibilityIdentifier("recipe-unmatched-\(item.text)")
                }
                // Each button takes only its own taps, not the row's.
                .buttonStyle(.borderless)
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
            }
            Spacer()
            Button(role: .destructive) {
                remove(item.id)
            } label: {
                Label("Remove", systemImage: "minus.circle")
                    .labelStyle(.iconOnly)
                    .minimumHitTarget()
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(Text("Remove \(item.text)"))
            .accessibilityIdentifier("recipe-unmatched-remove-\(item.text)")
        }
    }
}

/// A recipe's method and source link, shown for every recipe in the
/// recipe editor after its nutrition.
struct RecipeMethodSourceSections: View {
    @Binding var method: String
    @Binding var sourceLink: String

    var body: some View {
        Section("Method") {
            TextField("Method", text: $method, prompt: Text("Steps for making this recipe"), axis: .vertical)
                .lineLimit(3...)
                .accessibilityIdentifier("recipe-method")
        }
        Section {
            TextField("Link", text: $sourceLink, prompt: Text(verbatim: "https://example.com/recipe"))
                .autocorrectionDisabled()
                #if os(iOS)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .textContentType(.URL)
                #endif
                .accessibilityIdentifier("recipe-source")
            if case .valid(let link) = RecipeLink.parse(sourceLink), let url = URL(string: link) {
                Link(destination: url) {
                    Label("Open Link", systemImage: "safari")
                }
                .accessibilityIdentifier("recipe-source-open")
            }
        } header: {
            Text("Source")
        } footer: {
            if RecipeLink.parse(sourceLink) == .invalid {
                Text("Enter a web link, such as https://example.com/recipe.")
                    .foregroundStyle(.red)
                    .accessibilityIdentifier("recipe-source-invalid")
            }
        }
    }
}
