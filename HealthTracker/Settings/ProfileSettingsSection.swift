import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// The profile the maintenance formula needs: birth date, sex and height.
/// Every field is optional, saved on any device and synced through iCloud.
/// Birth date and sex save as they change; height saves when its field loses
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
            Toggle("Birth Date", isOn: hasBirthDate)
                .accessibilityIdentifier("profile.birthDateToggle")
            if let birthDate = saved.birthDate {
                DatePicker("Date", selection: birthDateBinding(birthDate), in: ...Date.now, displayedComponents: .date)
                    .accessibilityIdentifier("profile.birthDate")
            }
            Picker("Sex", selection: sexBinding) {
                Text("Not Set").tag(BodySex.notSet)
                Text("Female").tag(BodySex.female)
                Text("Male").tag(BodySex.male)
            }
            .accessibilityIdentifier("profile.sex")
            height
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
            Text("Used to estimate your maintenance calories until there’s enough logged food and weight to learn it.")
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

    /// Saves the typed height when it differs from what was shown. Empty
    /// fields clear it. A height of zero or less saves nothing and puts the
    /// fields back.
    private func saveHeight() {
        let typed = HeightFields(centimetres: centimetres, feet: feet, inches: inches)
        guard typed != shown else { return }
        let newHeight: Double?
        switch weightUnit {
        case .kilograms:
            newHeight = typed.centimetres
        case .pounds:
            newHeight = typed.feet == nil && typed.inches == nil
                ? nil
                : BodyProfile.centimetres(feet: typed.feet ?? 0, inches: typed.inches ?? 0)
        }
        if let newHeight, newHeight <= 0 {
            showSavedHeight()
            return
        }
        shown = typed
        update { $0.heightCentimetres = newHeight }
    }

    // MARK: - Birth date and sex

    private static var defaultBirthDate: Date {
        Calendar.current.date(byAdding: .year, value: -30, to: .now) ?? .now
    }

    private var hasBirthDate: Binding<Bool> {
        Binding(
            get: { saved.birthDate != nil },
            set: { isOn in
                update { $0.birthDate = isOn ? $0.birthDate ?? Self.defaultBirthDate : nil }
            }
        )
    }

    private func birthDateBinding(_ current: Date) -> Binding<Date> {
        Binding(
            get: { current },
            set: { newDate in update { $0.birthDate = newDate } }
        )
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
        modelContext.edit(undoManager: undoManager) {
            try? UserProfile.update(in: modelContext, change)
        }
        undoManager?.setActionName(String(localized: "Update Profile"))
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
            update { $0 = $0.filling(from: fromHealth) }
        }
    }
    #endif
}

#Preview("Profile") {
    Form { ProfileSettingsSection() }
        .modelContainer(AppStore.makeContainer(.inMemory))
}
