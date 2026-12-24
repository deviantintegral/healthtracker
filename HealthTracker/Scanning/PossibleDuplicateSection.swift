import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// What the scan review can do with a likely duplicate instead of saving a
/// new food. Nothing changes unless the user picks one.
struct DuplicateActions {
    /// Whether Update Existing also replaces the food's photo (the scan has
    /// a front photo).
    var replacesPhoto: Bool
    /// Use Existing: discard the scan and use this food. It gets the
    /// reviewed draft, whose barcode the user may have removed.
    var useExisting: (Food, FoodDraft) -> Void
    /// Update Existing: replace this food's label (and photo) with the
    /// reviewed draft, keeping its name, brand and notes.
    var updateExisting: (Food, FoodDraft) -> Void
}

/// Up to three existing foods that are probably the product being scanned,
/// at the top of the scan review.
struct PossibleDuplicateSection: View {
    let duplicates: [DuplicateFood]
    let draft: FoodDraft
    let actions: DuplicateActions
    /// Closes the review. The form passes its own `dismiss`, so the section
    /// doesn't depend on the environment inside a form row.
    let finish: () -> Void

    @AppStorage(PreferenceKey.energyUnit) private var energyUnit: EnergyUnit = .localeDefault
    @State private var pendingUpdate: Food?
    /// Every food in the store, to drop a match another window deleted or
    /// merged (`live(among:)`).
    @Query private var foods: [Food]

    var body: some View {
        let live = duplicates.live(among: foods)
        #if os(macOS)
        // Kept, empty, when nothing matches. The search runs again as the
        // name, brand and nutrition are typed, and on the Mac a section that
        // comes or goes above a text field takes the keyboard focus from it,
        // so the rest of the typing was lost (issue #365).
        section(live)
        #else
        // Absent, not empty, when nothing matches.
        if !live.isEmpty {
            section(live)
        }
        #endif
    }

    private func section(_ duplicates: [DuplicateFood]) -> some View {
        Section {
            ForEach(duplicates, id: \.food.persistentModelID) { duplicate in
                // Updating copies the draft onto the food, so it needs a
                // label the form itself would save.
                DuplicateRow(duplicate: duplicate, energyUnit: energyUnit, canUpdate: draft.isValid) {
                    actions.useExisting(duplicate.food, draft)
                    finish()
                } update: {
                    pendingUpdate = duplicate.food
                }
            }
        } header: {
            if !duplicates.isEmpty {
                Text("Possible Duplicate")
                    .accessibilityIdentifier("duplicate-section")
            }
        } footer: {
            if !duplicates.isEmpty {
                Text("This scan looks like a food you already have. Use that food, update it from this scan, or save the scan as a new food.")
            }
        }
        .alert(
            pendingUpdate.map { String(localized: "Update “\($0.name)”?") } ?? "",
            isPresented: Binding(get: { pendingUpdate != nil }, set: { if !$0 { pendingUpdate = nil } }),
            presenting: pendingUpdate
        ) { food in
            Button("Update") {
                actions.updateExisting(food, draft)
                pendingUpdate = nil
                finish()
            }
            .accessibilityIdentifier("duplicate-update-confirm")
            Button("Cancel", role: .cancel) { pendingUpdate = nil }
        } message: { food in
            Text(updateSummary(for: food))
        }
    }

    private func updateSummary(for food: Food) -> String {
        actions.replacesPhoto
            ? String(localized: "Replaces the nutrition and photo of \(food.name). Its name stays the same, and past logged foods don’t change.")
            : String(localized: "Replaces the nutrition of \(food.name). Its name and photo stay the same, and past logged foods don’t change.")
    }
}

extension [DuplicateFood] {
    /// The matches still in the store. Another window may merge or delete
    /// one while a form shows it: a view with a `@Query` of `foods` renders
    /// again then, and this drops the match before its deleted model is read.
    func live(among foods: [Food]) -> [DuplicateFood] {
        let ids = Set(foods.map(\.persistentModelID))
        return filter { !$0.food.isDeleted && ids.contains($0.food.persistentModelID) }
    }
}

/// One likely duplicate: what it is, why it matched, and what to do. Also
/// the scan's Product Found step, which offers Use Existing only (no
/// `update`) under its own identifier.
struct DuplicateRow: View {
    let duplicate: DuplicateFood
    let energyUnit: EnergyUnit
    var canUpdate = true
    /// Replaces the Use Existing button's identifier.
    var useIdentifier: String?
    let use: () -> Void
    var update: (() -> Void)?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var food: Food { duplicate.food }

    /// Side by side, or one above the other at accessibility sizes, where
    /// Update Existing was cut off at the row's edge.
    private var buttonLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(spacing: 16))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                if let thumbnail = food.thumbnailData {
                    FoodThumbnail(data: thumbnail, name: food.name, identifierPrefix: "duplicate-thumbnail")
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(food.name)
                    if let brand = food.brand {
                        Text(brand)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Text(verbatim: "\(food.energySummary(in: energyUnit)) · \(food.loggedDescription)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(duplicate.reasons.explanation)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("duplicate-row-\(food.name)")

            buttonLayout {
                Button("Use Existing", systemImage: "checkmark.circle", action: use)
                    .accessibilityLabel(Text("Use Existing: \(food.name)"))
                    .accessibilityIdentifier(useIdentifier ?? "duplicate-use-\(food.name)")
                if let update {
                    Button("Update Existing", systemImage: "arrow.triangle.2.circlepath", action: update)
                        .accessibilityLabel(Text("Update Existing: \(food.name)"))
                        .accessibilityIdentifier("duplicate-update-\(food.name)")
                        .disabled(!canUpdate)
                }
            }
            // Separate tap targets: a form row otherwise runs every button.
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 2)
    }
}

extension DuplicateReasons {
    /// Why a food matched, for people: "Same name and brand; nutrition
    /// within 5%", or "Same barcode; …" when the barcode matched, whatever
    /// the name.
    var explanation: String {
        let identity = switch (name, brand) {
        case _ where barcode: String(localized: "Same barcode")
        case (.same, .same): String(localized: "Same name and brand")
        case (.same, _): String(localized: "Same name")
        case (.similar, .same): String(localized: "Similar name, same brand")
        case (.similar, _): String(localized: "Similar name")
        }
        let nutrition = switch nutrition {
        case .close(let difference) where difference < 0.005:
            String(localized: "same nutrition")
        case .close(let difference):
            String(localized: "nutrition within \(difference.formatted(.percent.precision(.fractionLength(0)).rounded(rule: .up)))")
        case .mostlyClose:
            String(localized: "most nutrition values match")
        case .different:
            String(localized: "different nutrition")
        case .unknown:
            String(localized: "nutrition can’t be compared")
        }
        return "\(identity); \(nutrition)"
    }
}
