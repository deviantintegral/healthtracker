import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// The welcome's Current Weight: a number field in the body weight unit,
/// prefilled with the latest weigh-in (Apple Health's, once connected on the
/// page before) and its date and source below it. Like the other fields it
/// saves when it loses focus, on Return and when the page closes. What a
/// save does is `OnboardingRules.currentWeightAction`: an unchanged prefill
/// logs nothing, a new value logs one weigh-in with `logFromWelcome`, and
/// typing again on the same visit corrects that weigh-in with
/// `update(kilograms:)` rather than adding a second. A Health-origin weight
/// is never edited. Each write is one undoable edit named "Log Weight".
/// Skip Setup asks before a typed weight is lost (`UnsavedFields`).
struct WelcomeCurrentWeightSection: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    @Environment(UnsavedFields.self) private var unsavedFields: UnsavedFields?
    @AppStorage(PreferenceKey.bodyWeightUnit) private var weightUnit: BodyWeightUnit = .localeDefault
    @Query private var latestWeights: [WeightEntry]

    @State private var value: Double?
    /// The latest weigh-in as the field last showed or saved it (in the
    /// weight unit, to one decimal place).
    @State private var shownValue: Double?
    /// The sync ID of the weigh-in this visit logged, corrected by a later
    /// save. Looked up by sync ID, which survives Undo and Redo (Redo
    /// inserts a new object with the same sync ID); gone if it was undone.
    @State private var loggedSyncID: UUID?
    @FocusState private var focused: Bool

    init() {
        var descriptor = WeightEntry.newestFirst
        descriptor.fetchLimit = 1
        _latestWeights = Query(descriptor)
    }

    var body: some View {
        Section {
            LabeledContent("Current Weight") {
                HStack {
                    NumberField(title: "Current Weight", value: $value, maximumFractionDigits: 1)
                        .focused($focused)
                        .accessibilityIdentifier("welcome.currentWeight")
                    Text(weightUnit.rawValue)
                        .foregroundStyle(.secondary)
                }
            }
            .onSubmit {
                save()
                #if os(macOS)
                // Return ends editing, so Edit > Undo is Undo Log Weight.
                focused = false
                #endif
            }
            .onChange(of: focused) { save() }
            .onDisappear(perform: save)
            .reportsUnsavedField(.currentWeight, isUnsaved: hasUnsavedWeight, isFocused: focused, save: save)
            .onAppear(perform: showLatest)
            // Undo, a Health import or sync changed the latest weigh-in.
            .onChange(of: latestKilograms) {
                guard displayed(latestKilograms) != shownValue else { return }
                if !focused || value == shownValue { showLatest() }
            }
            .onChange(of: weightUnit) { showLatest() }
        } header: {
            Text("Current Weight")
        } footer: {
            if let source {
                Text(source)
                    .accessibilityIdentifier("welcome.currentWeightSource")
            } else {
                Text("Goals are measured from your trend weight, which starts with this weigh-in.")
            }
        }
    }

    private var latest: WeightEntry? { latestWeights.first }

    private var latestKilograms: Double? { latest?.kilograms }

    /// "From Apple Health, Dec 15" or "Logged Dec 15".
    private var source: String? {
        guard let latest else { return nil }
        let day = latest.timestamp.formatted(.dateTime.month(.abbreviated).day())
        switch latest.origin {
        case .health: return String(localized: "From Apple Health, \(day)")
        case .app: return String(localized: "Logged \(day)")
        }
    }

    private func showLatest() {
        let shown = displayed(latestKilograms)
        shownValue = shown
        value = shown
    }

    /// A weight in kg as the field shows it.
    private func displayed(_ kilograms: Double?) -> Double? {
        kilograms.map { rounded(weightUnit.value(fromKilograms: $0)) }
    }

    private func rounded(_ value: Double) -> Double {
        (value * 10).rounded() / 10
    }

    /// Whether the field holds a weight `save` would log or correct.
    private var hasUnsavedWeight: Bool {
        OnboardingRules.currentWeightAction(
            typed: value.map(rounded), prefilled: shownValue, loggedThisVisit: false) != .none
    }

    /// Saves nothing while Skip Setup asks, or after it's confirmed.
    private func save() {
        guard unsavedFields?.savesFields ?? true else { return }
        let typed = value.map(rounded)
        let logged = loggedSyncID.flatMap(loggedEntry)
        switch OnboardingRules.currentWeightAction(typed: typed, prefilled: shownValue, loggedThisVisit: logged != nil) {
        case .none:
            // Empty or not above zero: put the field back.
            if (typed ?? 0) <= 0 { value = shownValue }
            return
        case .log:
            guard let typed else { return }
            let kilograms = weightUnit.kilograms(from: typed)
            let entry = modelContext.edit(undoManager: undoManager) {
                WeightEntry.logFromWelcome(kilograms: kilograms, in: modelContext)
            }
            loggedSyncID = entry.syncID
        case .correct:
            guard let typed, let logged else { return }
            modelContext.edit(undoManager: undoManager) {
                // The entry this page logged is app-origin, so this never
                // edits a Health weight; `update` refuses one anyway.
                try? logged.update(kilograms: weightUnit.kilograms(from: typed))
            }
        }
        undoManager?.setActionName(String(localized: "Log Weight"))
        shownValue = typed
    }

    /// The app-origin weigh-in with `syncID`, if it still exists.
    private func loggedEntry(_ syncID: UUID) -> WeightEntry? {
        let descriptor = FetchDescriptor<WeightEntry>(predicate: #Predicate { $0.syncID == syncID })
        return (try? modelContext.fetch(descriptor))?.first { $0.origin == .app }
    }
}
