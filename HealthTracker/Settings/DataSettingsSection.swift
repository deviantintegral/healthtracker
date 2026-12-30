import HealthStore
import SwiftData
import SwiftUI

/// Settings > Backup & Restore: export a backup or CSV files, restore from a backup,
/// restore the safety copy taken before the last restore or Fresh Start, and
/// Fresh Start. The actions run through `request`, handled by the view's
/// `backupFlow`.
struct DataSettingsSection: View {
    @Binding var request: DataAction?

    @Query(DataSettingsSection.first(Food.self)) private var foods: [Food]
    @Query(DataSettingsSection.first(Meal.self)) private var meals: [Meal]
    @Query(DataSettingsSection.first(WeightEntry.self)) private var weights: [WeightEntry]
    @Query(DataSettingsSection.first(CalorieGoal.self)) private var goals: [CalorieGoal]
    @Query(DataSettingsSection.first(NutrientGoal.self)) private var nutrientGoals: [NutrientGoal]
    @Query(DataSettingsSection.first(DailyActivity.self)) private var activity: [DailyActivity]

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var safetyBackupDate: Date?
    @State private var hasSafetyBackup = false

    private static func first<Model: PersistentModel>(_ type: Model.Type) -> FetchDescriptor<Model> {
        var descriptor = FetchDescriptor<Model>()
        descriptor.fetchLimit = 1
        return descriptor
    }

    /// Daily activity alone isn't worth exporting: it comes back from Health.
    private var isEmpty: Bool {
        foods.isEmpty && meals.isEmpty && weights.isEmpty && goals.isEmpty && nutrientGoals.isEmpty
    }

    /// Fresh Start also erases Active Energy, so a store with only that
    /// still has something to erase.
    private var hasNothingToErase: Bool {
        isEmpty && activity.isEmpty
    }

    var body: some View {
        Section {
            row(
                title: "Backup",
                detail: isEmpty
                    ? String(localized: "Nothing to export yet. Log a meal or a weight first.")
                    : String(localized: "Everything in one file you can restore later."),
                button: "Export…",
                accessibilityLabel: "Export Backup",
                identifier: "data-export-backup",
                action: .exportBackup
            )
            .disabled(isEmpty)
            row(
                title: "Spreadsheet",
                detail: isEmpty
                    ? String(localized: "Nothing to export yet.")
                    : String(localized: "Your food log and weights as CSV files."),
                button: "Export…",
                accessibilityLabel: "Export as CSV",
                identifier: "data-export-csv",
                action: .exportCSV
            )
            .disabled(isEmpty)
            row(
                title: "Restore",
                detail: String(localized: "Replace all data with a backup file."),
                button: "Restore…",
                accessibilityLabel: "Restore from Backup",
                identifier: "data-restore",
                action: .restoreBackup
            )
            row(
                title: "Undo Last Restore",
                detail: previousDataDetail,
                button: "Restore",
                accessibilityLabel: "Restore Previous Data",
                identifier: "data-restore-previous",
                action: .restorePrevious
            )
            .disabled(!hasSafetyBackup)
            row(
                title: "Fresh Start",
                detail: hasNothingToErase
                    ? String(localized: "Nothing to erase.")
                    : String(localized: "Erase all foods, meals, goals, the weights you entered and Active Energy. A safety copy is saved first."),
                button: "Erase…",
                role: .destructive,
                accessibilityLabel: "Fresh Start",
                identifier: "data-fresh-start",
                action: .freshStart
            )
            .disabled(hasNothingToErase)
        } footer: {
            #if os(macOS)
            Text("Backups are files you keep, in a folder on your Mac or in iCloud Drive. Display units aren’t included.")
            #else
            Text("Backups are files you keep, in Files or iCloud Drive. Display units aren’t included.")
            #endif
        }
        .task { loadSafetyBackup() }
        .onReceive(NotificationCenter.default.publisher(for: .healthTrackerDataRestored)) { _ in
            loadSafetyBackup()
        }
    }

    private var previousDataDetail: String {
        guard hasSafetyBackup else {
            return String(localized: "Undoes a restore or Fresh Start. Available after you restore a backup or start fresh.")
        }
        guard let safetyBackupDate else {
            return String(localized: "Undoes the last restore or Fresh Start.")
        }
        return String(localized: "Undoes the last restore or Fresh Start. Data from \(safetyBackupDate.formatted(date: .abbreviated, time: .shortened)).")
    }

    private func row(
        title: LocalizedStringKey,
        detail: String,
        button: LocalizedStringKey,
        role: ButtonRole? = nil,
        accessibilityLabel: LocalizedStringKey,
        identifier: String,
        action: DataAction
    ) -> some View {
        AdaptiveRow(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !dynamicTypeSize.isAccessibilitySize {
                Spacer(minLength: 8)
            }
            Button(button, role: role) { request = action }
                .buttonStyle(.bordered)
                .accessibilityLabel(accessibilityLabel)
                .accessibilityIdentifier(identifier)
        }
    }

    private func loadSafetyBackup() {
        let latest = BackupFiles.safetyBackups.latest()
        hasSafetyBackup = latest != nil
        safetyBackupDate = latest?.backup.exportedAt
    }
}
