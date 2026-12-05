import HealthCore
import SwiftUI

/// Logs a weight, now, in the iPhone's weight unit. The Digital Crown (or a
/// VoiceOver swipe) changes the value by 0.1, starting at the last weight.
struct WeightLogView: View {
    @Environment(WatchSession.self) private var session

    var body: some View {
        Group {
            if let snapshot = session.snapshot {
                WeightPicker(unit: snapshot.weightUnit, latestKilograms: snapshot.latestWeightKilograms)
            } else {
                // The unit isn't known until the iPhone sends it.
                OpenOnIPhoneView()
            }
        }
        .navigationTitle("Weight")
    }
}

private struct WeightPicker: View {
    let unit: SiriAnswers.WeightUnit
    let latestKilograms: Double?

    @Environment(WatchSession.self) private var session
    @State private var value: Double = 0

    private var bounds: ClosedRange<Double> { WatchWeightPicker.bounds(unit) }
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
            }
        }
        .onChange(of: Start(unit: unit, latestKilograms: latestKilograms), initial: true) { _, start in
            value = WatchWeightPicker.startingValue(latestKilograms: start.latestKilograms, unit: start.unit)
        }
    }
}
