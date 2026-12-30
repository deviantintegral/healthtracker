import HealthCore
import HealthStore
import SwiftData
import SwiftUI

/// The protein and sodium goals, one row each. They save like the Daily Goal
/// field: no Save button, and a save applies from today.
struct NutrientGoalSettingsSection: View {
    /// Called after a Clear button with its Undo banner (iOS).
    let onClear: (UndoOffer?) -> Void

    @Query(NutrientGoal.history) private var goals: [NutrientGoal]
    /// The field being edited. Shared, so either Clear button ends it.
    @FocusState private var focusedNutrient: Nutrient?

    var body: some View {
        let inEffect = NutrientGoalSelector.goals(on: .today, in: goals.map(\.record))
        Section {
            ForEach(NutrientGoalRule.nutrients) { nutrient in
                NutrientGoalRow(
                    nutrient: nutrient, savedAmount: inEffect[nutrient]?.amount,
                    focus: $focusedNutrient, isFocused: focusedNutrient == nutrient, onClear: onClear
                )
            }
        } header: {
            Text("Protein and Sodium")
        } footer: {
            Text("Protein is an amount to reach, and sodium an amount to stay under. Each applies from today. Past days keep the goal they had.")
        }
    }
}

/// One nutrient's goal: its field and, once a goal is set, its Clear button.
/// The button is inside the row because saving one field would otherwise
/// insert a row above the next, which takes a field's focus (#365).
private struct NutrientGoalRow: View {
    let nutrient: Nutrient
    /// Today's goal; `nil` when there is none.
    let savedAmount: Double?
    let focus: FocusState<Nutrient?>.Binding
    let isFocused: Bool
    let onClear: (UndoOffer?) -> Void

    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager

    @State private var goalValue: Double?
    /// The value the field was last filled with or saved, as displayed
    /// (rounded). Only a different value is saved, so a second save trigger
    /// writes nothing.
    @State private var shownValue: Double?
    /// Set by Clear until the field is edited again or the goal is back. A
    /// field whose edit ends can write its old text back, which mustn't set
    /// the goal again.
    @State private var isCleared = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            LabeledContent(NutrientGoalText.name(nutrient)) {
                HStack {
                    NumberField(
                        title: NutrientGoalRule.kind(for: nutrient) == .limit ? "Limit" : "Goal",
                        value: $goalValue, maximumFractionDigits: 0
                    )
                    .focused(focus, equals: nutrient)
                    // Not just "Goal", which is Daily Goal's name too.
                    .accessibilityLabel(NutrientGoalText.name(nutrient))
                    .accessibilityIdentifier("nutrientGoal.\(nutrient.rawValue)")
                    Text(nutrient.unit.rawValue)
                        .foregroundStyle(.secondary)
                }
            }
            if savedAmount != nil {
                Button(NutrientGoalText.clearAction(nutrient), role: .destructive, action: clear)
                    // For the largest text sizes, where the title wraps.
                    .multilineTextAlignment(.leading)
                    #if os(iOS)
                    // So a tap on the row presses nothing. On the Mac this
                    // style looks like a caption, and rows aren't pressed.
                    .buttonStyle(.borderless)
                    #endif
                    .accessibilityIdentifier("nutrientGoal.clear.\(nutrient.rawValue)")
            }
        }
        .onSubmit {
            save()
            #if os(macOS)
            // Return ends editing, so Edit > Undo is the goal's rather than
            // the field's own typing undo.
            focus.wrappedValue = nil
            #endif
        }
        .onChange(of: isFocused) {
            if isFocused { isCleared = false }
            save()
        }
        .onChange(of: goalValue) {
            if isCleared, !isFocused, goalValue != nil { goalValue = nil }
        }
        .onDisappear(perform: save)
        .onAppear(perform: showSavedGoal)
        // Undo, sync or another window changed today's goal: show it, unless
        // the user is typing a different number. That number is then compared
        // with the new goal, and emptying the field brings the new goal back.
        // Closing Settings can't write the old number back.
        .onChange(of: savedAmount) {
            if savedAmount != nil { isCleared = false }
            let shown = displayed(savedAmount)
            // This row's own save or clear already shows its value.
            guard shown != shownValue else { return }
            if !isFocused || goalValue == shownValue { goalValue = shown }
            shownValue = shown
        }
    }

    private func showSavedGoal() {
        let shown = displayed(savedAmount)
        shownValue = shown
        goalValue = shown
    }

    /// A stored amount as the field shows it: whole, like the field.
    private func displayed(_ amount: Double?) -> Double? {
        amount.map { $0.rounded() }
    }

    /// Saves the typed goal when it's above zero and differs from what the
    /// field showed. Anything else saves nothing and puts the field back.
    private func save() {
        guard !isCleared else {
            goalValue = nil
            return
        }
        guard let goalValue, goalValue > 0 else {
            goalValue = shownValue
            return
        }
        guard goalValue != shownValue else { return }
        let today = LoggedDay.today
        modelContext.edit(undoManager: undoManager) {
            _ = try? NutrientGoal.set(nutrient, amount: goalValue, from: today, in: modelContext)
        }
        undoManager?.setActionName(NutrientGoalText.setAction(nutrient))
        shownValue = goalValue
    }

    private func clear() {
        let today = LoggedDay.today
        modelContext.edit(undoManager: undoManager) {
            _ = try? NutrientGoal.set(nutrient, amount: nil, from: today, in: modelContext)
        }
        onClear(UndoOffer.after(
            actionName: NutrientGoalText.clearAction(nutrient),
            message: NutrientGoalText.clearedMessage(nutrient),
            undoManager: undoManager,
            systemImage: "xmark.circle"
        ))
        // Emptied even mid-typing, so the field's next save writes nothing
        // and can't set the goal again.
        isCleared = true
        goalValue = nil
        shownValue = nil
        // On the Mac a field keeps its typing undo while it has the focus,
        // even after Settings is closed and opened again, so Edit > Undo
        // would undo that typing rather than this.
        focus.wrappedValue = nil
    }
}

/// Every protein and sodium goal and the day it applied from, newest first.
struct NutrientGoalHistorySection: View {
    @Query(NutrientGoal.history) private var goals: [NutrientGoal]

    var body: some View {
        let rows = NutrientGoalSelector.history(of: goals.map(\.record))
        if !rows.isEmpty {
            Section("Protein and Sodium History") {
                ForEach(rows, id: \.rowID) { row in
                    if let nutrient = row.nutrient {
                        LabeledContent {
                            Text(row.amount.map { nutrient.format($0) } ?? NutrientGoalText.none(nutrient))
                        } label: {
                            Text(row.effectiveFrom.start(in: .current).formatted(date: .abbreviated, time: .omitted))
                            Text(NutrientGoalText.name(nutrient))
                        }
                        // One element, so each goal is one row to VoiceOver.
                        .accessibilityElement(children: .combine)
                        .accessibilityIdentifier("nutrient-goal-history-row")
                    }
                }
            }
        }
    }
}

private extension NutrientGoalRecord {
    /// The history has one row per nutrient and day.
    var rowID: String { "\(nutrientRaw) \(effectiveFrom)" }
}
