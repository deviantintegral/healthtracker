import HealthCore
import SwiftUI

/// Logs a weight, now, in the iPhone's weight unit. The Digital Crown (or a
/// VoiceOver swipe) changes the value by 0.1, starting at the last weight.
/// Below, the latest weight and its time, with Edit when it was entered in
/// HealthTracker (weights from Apple Health are read-only).
struct WeightLogView: View {
    @Environment(WatchSession.self) private var session

    var body: some View {
        Group {
            if let snapshot = session.snapshot {
                WeightPicker(unit: snapshot.weightUnit, latest: snapshot.latestWeight, goalText: Self.goalText(snapshot))
            } else {
                // The unit isn't known until the iPhone sends it.
                OpenOnIPhoneView(state: .noSnapshot)
            }
        }
        .navigationTitle("Weight")
    }

    /// "Trend 79.6 kg · 2.4 kg to go · by Mar 12" or "Goal Reached · Trend
    /// 75.2 kg", worded on the iPhone's
    /// rules (`WeightGoalText`) from the snapshot; `nil` with no goal. The
    /// watch computes nothing else.
    private static func goalText(_ snapshot: WatchSnapshot) -> String? {
        guard snapshot.goalKilograms != nil else { return nil }
        return WeightGoalText.progress(
            weightToGoKilograms: snapshot.weightToGoKilograms,
            date: snapshot.goalDisplayDate,
            isReached: snapshot.goalReached ?? false,
            unreachable: snapshot.goalUnreachable,
            trendKilograms: snapshot.trendKilograms,
            unit: snapshot.weightUnit,
            today: snapshot.day
        )
    }
}

private struct WeightPicker: View {
    let unit: SiriAnswers.WeightUnit
    let latest: WatchSnapshot.LatestWeight?
    /// The weight goal's progress line; `nil` with no goal.
    let goalText: String?

    @Environment(WatchSession.self) private var session
    @State private var value: Double = 0
    @State private var editing: WatchSnapshot.LatestWeight?

    private var text: String { WatchWeightPicker.text(value, unit: unit) }
    private var state: WatchSession.LogState? { session.states[WatchSession.weightKey] }

    /// Restarts the picker when the unit or the last weight changes.
    private struct Start: Equatable {
        var unit: SiriAnswers.WeightUnit
        var latestKilograms: Double?
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                WeightCrownValue(value: $value, unit: unit)
                    .accessibilityIdentifier("watch-weight-value")
                Button("Log") {
                    session.logWeight(kilograms: WatchWeightPicker.kilograms(fromDisplayValue: WatchWeightPicker.rounded(value), unit: unit))
                }
                .buttonStyle(.borderedProminent)
                .disabled(state == .sending)
                .accessibilityHint("Logs \(text) now")
                .accessibilityIdentifier("watch-log-weight")
                LogStateLabel(state: state)
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                if let latest {
                    LatestWeightLine(weight: latest, unit: unit) { editing = latest }
                        .padding(.top, 4)
                }
                if let goalText {
                    Text(goalText)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("watch.weightGoalLine")
                }
            }
        }
        .onChange(of: Start(unit: unit, latestKilograms: latest?.kilograms), initial: true) { _, start in
            value = WatchWeightPicker.startingValue(latestKilograms: start.latestKilograms, unit: start.unit)
        }
        .sheet(item: $editing) { weight in
            WeightEditSheet(weight: weight, unit: unit)
        }
    }
}

/// "Last: 72.4 kg · Today 7:42", then Edit, or a note that the weight came
/// from Apple Health. A weight still queued on the watch isn't here yet:
/// this is the snapshot's latest, which the iPhone has logged.
private struct LatestWeightLine: View {
    let weight: WatchSnapshot.LatestWeight
    let unit: SiriAnswers.WeightUnit
    let edit: () -> Void

    @Environment(WatchSession.self) private var session

    /// The edit's outcome while the weight it edited is still the latest.
    /// A failure stays even when it isn't: an edit of a weight deleted on
    /// the iPhone comes back with a snapshot whose latest weight is
    /// another one.
    private var editState: WatchSession.LogState? {
        let state = session.states[WatchSession.weightEditKey]
        if session.editedWeightID == weight.id { return state }
        if case .failed = state { return state }
        return nil
    }

    var body: some View {
        VStack(spacing: 4) {
            Text(WatchWeightPicker.lastText(weight, unit: unit))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("watch-last-weight")
            if weight.isEditable {
                Button("Edit", action: edit)
                    .buttonStyle(.bordered)
                    // One edit at a time: a second would hide the first's
                    // outcome.
                    .disabled(editState == .sending || editState == .queued)
                    .accessibilityLabel("Edit Last Weight")
                    .accessibilityIdentifier("watch-edit-weight")
                LogStateLabel(state: editState, successText: "Saved", queuedText: "Sent, will save when your iPhone is nearby")
                    .font(.footnote)
                    .multilineTextAlignment(.center)
            } else {
                Label("From Apple Health", systemImage: "heart.fill")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("watch-last-weight-health")
            }
        }
    }
}

/// Changes the value of the latest weight with its own crown picker,
/// starting at that weight. Save sends the edit to the iPhone and closes
/// the sheet; the outcome shows on the Weight page.
private struct WeightEditSheet: View {
    let weight: WatchSnapshot.LatestWeight
    let unit: SiriAnswers.WeightUnit

    @Environment(WatchSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var value: Double

    init(weight: WatchSnapshot.LatestWeight, unit: SiriAnswers.WeightUnit) {
        self.weight = weight
        self.unit = unit
        _value = State(initialValue: WatchWeightPicker.startingValue(latestKilograms: weight.kilograms, unit: unit))
    }

    private var startingValue: Double {
        WatchWeightPicker.startingValue(latestKilograms: weight.kilograms, unit: unit)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 8) {
                    WeightCrownValue(value: $value, unit: unit)
                        .accessibilityIdentifier("watch-edit-weight-value")
                    Button("Save") {
                        session.editWeight(weight, kilograms: WatchWeightPicker.kilograms(fromDisplayValue: WatchWeightPicker.rounded(value), unit: unit))
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                    // Nothing to save until the value changes.
                    .disabled(WatchWeightPicker.rounded(value) == WatchWeightPicker.rounded(startingValue))
                    .accessibilityHint("Changes this weight to \(WatchWeightPicker.text(value, unit: unit))")
                    .accessibilityIdentifier("watch-save-weight")
                }
            }
            .navigationTitle("Edit Weight")
        }
    }
}

/// The weight value, set with the Digital Crown (or a VoiceOver swipe) in
/// steps of 0.1 within the picker's bounds.
private struct WeightCrownValue: View {
    @Binding var value: Double
    let unit: SiriAnswers.WeightUnit

    private var bounds: ClosedRange<Double> { WatchWeightPicker.bounds(unit) }
    private var text: String { WatchWeightPicker.text(value, unit: unit) }

    var body: some View {
        Text(text)
            .font(.system(.title, design: .rounded).bold())
            .monospacedDigit()
            .minimumScaleFactor(0.6)
            .lineLimit(1)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .focusable()
            .digitalCrownRotation(
                $value,
                from: bounds.lowerBound,
                through: bounds.upperBound,
                by: WatchWeightPicker.step,
                sensitivity: .low,
                isContinuous: false,
                isHapticFeedbackEnabled: true
            )
            .accessibilityElement()
            .accessibilityLabel("Weight")
            .accessibilityValue(text)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: value = WatchWeightPicker.clamp(WatchWeightPicker.rounded(value + WatchWeightPicker.step), to: unit)
                case .decrement: value = WatchWeightPicker.clamp(WatchWeightPicker.rounded(value - WatchWeightPicker.step), to: unit)
                @unknown default: break
                }
            }
    }
}
