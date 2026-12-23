import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// The profile the maintenance formula needs: birth date, sex and height.
/// Every field is optional, saved on any device and synced through iCloud.
/// Birth date saves only once a date is picked (never a made-up default),
/// sex as it changes; height saves when its field loses
/// focus, when it's submitted (Return) and when Settings closes, like the
/// Weight Goal field. Height shows in cm when the weight unit is kg and in
/// feet and inches when it's lb, and is stored in cm.
///
/// Every change goes through `UserProfile.update` inside one undoable edit,
/// named "Update Profile". On iPhone and iPad with Apple Health connected,
/// Fill from Health fills the empty fields only. The Weight Goal section
/// hashes the profile, so its result refreshes after any change here.
struct ProfileSettingsSection: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    /// The welcome's, so Skip Setup can ask before a typed height is lost;
    /// `nil` in Settings.
    @Environment(UnsavedFields.self) private var unsavedFields: UnsavedFields?
    @AppStorage(PreferenceKey.bodyWeightUnit) private var weightUnit: BodyWeightUnit = .localeDefault
    @Query(sort: [SortDescriptor(\UserProfile.updatedAt, order: .reverse), SortDescriptor(\UserProfile.createdAt)])
    private var profiles: [UserProfile]
    #if os(iOS)
    @Environment(HealthSyncCoordinator.self) private var healthSync: HealthSyncCoordinator?
    @State private var isFilling = false
    #endif

    @State private var centimetres: Double?
    @State private var feet: Double?
    @State private var inches: Double?
    /// The height fields as last filled in or saved. Only a different value
    /// is saved, so showing 177.5 cm as 5 ft 10 in never rewrites it.
    @State private var shown = HeightFields()
    @FocusState private var focus: HeightField?

    private enum HeightField: Hashable {
        case centimetres, feet, inches
    }

    private struct HeightFields: Equatable {
        var centimetres: Double?
        var feet: Double?
        var inches: Double?
    }

    var body: some View {
        Section {
            OptionalDateRow(
                title: "Birth Date", removeTitle: "Remove Birth Date", value: saved.birthDate,
                range: Self.birthDateRange, draftDefault: Self.birthDateDraft, identifier: "profile.birthDate"
            ) { date in
                guard date != saved.birthDate else { return }
                update { $0.birthDate = date }
            }
            Picker("Sex", selection: sexBinding) {
                Text("Not Set").tag(BodySex.notSet)
                Text("Female").tag(BodySex.female)
                Text("Male").tag(BodySex.male)
            }
            .accessibilityIdentifier("profile.sex")
            // On the row: the Section's modifiers below reach its header and
            // footer too.
            height
                .reportsUnsavedField(.height, isUnsaved: hasUnsavedHeight, isFocused: focus != nil, save: saveHeight)
            #if os(iOS)
            if let healthSync, healthSync.isAvailable, healthSync.isConnected {
                Button("Fill from Apple Health", action: fillFromHealth)
                    .disabled(isFilling || !hasEmptyField)
                    .accessibilityIdentifier("profile.fillFromHealth")
            }
            #endif
        } header: {
            Text("Profile")
        } footer: {
            Text("Used to initially estimate your maintenance calories.")
        }
        .onAppear(perform: showSavedHeight)
        .onDisappear(perform: saveHeight)
        .onChange(of: focus) { saveHeight() }
        .onChange(of: savedHeight) {
            // Undo, sync, Fill from Health or another window changed it.
            if focus == nil { showSavedHeight() }
        }
        .onChange(of: weightUnit) { showSavedHeight() }
    }

    // MARK: - Height

    @ViewBuilder private var height: some View {
        switch weightUnit {
        case .kilograms:
            LabeledContent("Height") {
                HStack {
                    NumberField(title: "Height", value: $centimetres, maximumFractionDigits: 1)
                        .focused($focus, equals: .centimetres)
                        .accessibilityIdentifier("profile.heightCentimetres")
                    Text("cm")
                        .foregroundStyle(.secondary)
                }
            }
            .onSubmit(submitHeight)
        case .pounds:
            LabeledContent("Height") {
                HStack {
                    NumberField(title: "Feet", value: $feet, maximumFractionDigits: 0)
                        .focused($focus, equals: .feet)
                        .accessibilityIdentifier("profile.heightFeet")
                    Text("ft")
                        .foregroundStyle(.secondary)
                    NumberField(title: "Inches", value: $inches, maximumFractionDigits: 1)
                        .focused($focus, equals: .inches)
                        .accessibilityIdentifier("profile.heightInches")
                    Text("in")
                        .foregroundStyle(.secondary)
                }
            }
            .onSubmit(submitHeight)
        }
    }

    private func submitHeight() {
        saveHeight()
        #if os(macOS)
        // Return ends editing, so Edit > Undo is Undo Update Profile rather
        // than the field's own typing undo.
        focus = nil
        #endif
    }

    /// The stored height, from `profiles`, so the view updates when it changes.
    private var savedHeight: Double? { saved.heightCentimetres }

    /// The height fields for a stored height, as the weight unit shows them.
    private func fields(for heightCentimetres: Double?) -> HeightFields {
        guard let heightCentimetres else { return HeightFields() }
        switch weightUnit {
        case .kilograms:
            return HeightFields(centimetres: (heightCentimetres * 10).rounded() / 10)
        case .pounds:
            let split = BodyProfile.feetAndInches(centimetres: heightCentimetres)
            return HeightFields(feet: Double(split.feet), inches: Double(split.inches))
        }
    }

    private func showSavedHeight() {
        let fields = fields(for: savedHeight)
        shown = fields
        centimetres = fields.centimetres
        feet = fields.feet
        inches = fields.inches
    }

    /// The height fields as they are now.
    private var typedHeight: HeightFields {
        HeightFields(centimetres: centimetres, feet: feet, inches: inches)
    }

    /// The height in cm that `fields` hold; `nil` when they're empty.
    private func heightCentimetres(from fields: HeightFields) -> Double? {
        switch weightUnit {
        case .kilograms:
            return fields.centimetres
        case .pounds:
            guard fields.feet != nil || fields.inches != nil else { return nil }
            return BodyProfile.centimetres(feet: fields.feet ?? 0, inches: fields.inches ?? 0)
        }
    }

    /// Whether the fields hold a height `saveHeight` would write: changed,
    /// and above zero or emptied.
    private var hasUnsavedHeight: Bool {
        let typed = typedHeight
        guard typed != shown else { return false }
        return heightCentimetres(from: typed).map { $0 > 0 } ?? true
    }

    /// Saves the typed height when it differs from what was shown. Empty
    /// fields clear it. A height of zero or less saves nothing and puts the
    /// fields back. Saves nothing while the welcome's Skip Setup asks, or
    /// after it's confirmed.
    private func saveHeight() {
        guard unsavedFields?.savesFields ?? true else { return }
        let typed = typedHeight
        guard typed != shown else { return }
        let newHeight = heightCentimetres(from: typed)
        if let newHeight, newHeight <= 0 {
            showSavedHeight()
            return
        }
        shown = typed
        update { $0.heightCentimetres = newHeight }
    }

    // MARK: - Birth date and sex

    /// Where the picker starts for a new birth date: 30 years ago. Only a
    /// date the user picks is saved, so this never feeds the estimate.
    private static var birthDateDraft: Date {
        Calendar.current.date(byAdding: .year, value: -30, to: .now) ?? .now
    }

    /// Up to today, back 120 years.
    private static var birthDateRange: ClosedRange<Date> {
        (Calendar.current.date(byAdding: .year, value: -120, to: .now) ?? .distantPast)...Date.now
    }

    private var sexBinding: Binding<BodySex> {
        Binding(
            get: { saved.sex },
            set: { newSex in update { $0.sex = newSex } }
        )
    }

    // MARK: - Saving

    /// The stored profile; empty without a record.
    private var saved: BodyProfile {
        profiles.first?.profile ?? BodyProfile()
    }

    private func update(_ change: (inout BodyProfile) -> Void) {
        modelContext.updateProfile(undoManager: undoManager, change)
    }

    // MARK: - Fill from Health

    #if os(iOS)
    private var hasEmptyField: Bool {
        let profile = saved
        return profile.birthDate == nil || profile.sex == .notSet || profile.heightCentimetres == nil
    }

    /// Reads Health and fills the empty fields in one undoable edit. Typed
    /// values stay, and nothing is written to Health.
    private func fillFromHealth() {
        guard let healthSync, !isFilling else { return }
        // Save a height typed just now first, so it isn't overwritten.
        focus = nil
        saveHeight()
        isFilling = true
        Task {
            let fromHealth = await healthSync.readProfile()
            isFilling = false
            guard let fromHealth else { return }
            modelContext.fillProfile(from: fromHealth, undoManager: undoManager)
        }
    }
    #endif
}

extension ModelContext {
    /// Changes the profile in one undoable edit named "Update Profile".
    @MainActor
    func updateProfile(undoManager: UndoManager?, _ change: (inout BodyProfile) -> Void) {
        editProfile(undoManager: undoManager) { try UserProfile.update(in: self, change) }
    }

    /// Fills the profile's empty fields from Apple Health's `health`, for
    /// Fill from Apple Health and the welcome's Connect. Saved values stay.
    /// With nothing to fill, nothing is written or added to Undo.
    @MainActor
    func fillProfile(from health: BodyProfile, undoManager: UndoManager?) {
        guard let saved = try? UserProfile.bodyProfile(in: self), saved.filling(from: health) != saved else { return }
        editProfile(undoManager: undoManager) { try UserProfile.fill(from: health, in: self) }
    }

    @MainActor
    private func editProfile(undoManager: UndoManager?, _ change: () throws -> Void) {
        edit(undoManager: undoManager) {
            try? change()
        }
        undoManager?.setActionName(String(localized: "Update Profile"))
    }
}

#Preview("Profile") {
    Form { ProfileSettingsSection() }
        .modelContainer(AppStore.makeContainer(.inMemory))
}
