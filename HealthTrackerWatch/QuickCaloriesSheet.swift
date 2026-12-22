import HealthCore
import SwiftUI

/// Quick Calories on the watch: a number pad for the energy of one serving,
/// in the iPhone's energy unit, with Log on the pad, and below it − and +
/// for the servings. Log sends the request and closes the sheet; what
/// became of it, and its Undo, show on the Log page. The watch enters no
/// name or macros, so the entry is named "Quick Calories"; the iPhone can
/// edit it. The rules (which digits the pad takes, the limits, the text)
/// are HealthCore's `WatchQuickCaloriesEntry`.
struct QuickCaloriesSheet: View {
    @Environment(WatchSession.self) private var session
    @Environment(\.dismiss) private var dismiss
    @State private var entry: WatchQuickCaloriesEntry

    init(unit: EnergyUnit) {
        _entry = State(initialValue: WatchQuickCaloriesEntry(unit: unit))
    }

    var body: some View {
        NavigationStack {
            // Scrolls, so nothing has to fit: the pad fits the smallest
            // watch at the default text size, and the servings follow it.
            ScrollView {
                VStack(spacing: 4) {
                    Text(entry.energyText())
                        .font(.system(.title2, design: .rounded).bold())
                        .monospacedDigit()
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        // Dimmed until a digit is typed: "0 kcal" isn't a value.
                        .foregroundStyle(entry.energy == nil ? HierarchicalShapeStyle.secondary : .primary)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Energy")
                        .accessibilityValue(entry.energyText())
                        .accessibilityIdentifier("watch-quick-energy")
                    NumberPad(entry: $entry, log: log)
                    ServingsRow(entry: $entry)
                        .padding(.top, 2)
                    if let total = entry.totalLine() {
                        Text(total)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("watch-quick-total")
                    }
                }
            }
            .navigationTitle("Quick Calories")
        }
    }

    private func log() {
        guard let value = entry.quickCalories, let energy = entry.totalEnergyText() else { return }
        session.logQuickCalories(value, energyText: energy)
        dismiss()
    }
}

/// The digits 1 to 9 as on a phone, with Delete, 0 and Log down the right
/// side: three rows, so the whole pad and the energy fit without scrolling
/// (a fourth row doesn't, even on a 42 mm watch). A key the entry wouldn't
/// take (a leading zero, a digit past the limit) is disabled, as Log is
/// until there's an energy.
private struct NumberPad: View {
    @Binding var entry: WatchQuickCaloriesEntry
    let log: () -> Void

    var body: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            GridRow {
                key(1)
                key(2)
                key(3)
                Button {
                    entry.deleteLastDigit()
                } label: {
                    Image(systemName: "delete.left")
                }
                .disabled(entry.digits.isEmpty)
                .accessibilityLabel("Delete")
                .accessibilityIdentifier("watch-quick-delete")
            }
            GridRow {
                key(4)
                key(5)
                key(6)
                key(0)
            }
            GridRow {
                key(7)
                key(8)
                key(9)
                Button("Log", action: log)
                    .buttonStyle(PadKeyStyle(isProminent: true))
                    .disabled(entry.quickCalories == nil)
                    .accessibilityHint(logHint)
                    .accessibilityIdentifier("watch-quick-log")
            }
        }
        .buttonStyle(PadKeyStyle())
    }

    private func key(_ digit: Int) -> some View {
        Button {
            entry.type(digit: digit)
        } label: {
            Text(digit, format: .number)
        }
        .disabled(!entry.accepts(digit: digit))
        .accessibilityIdentifier("watch-quick-key-\(digit)")
    }

    /// "Logs 855 kcal to the current meal", as a food row's hint reads.
    private var logHint: Text {
        if let total = entry.totalEnergyText() {
            Text("Logs \(total) to the current meal")
        } else {
            Text(verbatim: "")
        }
    }
}

/// "− 3 servings +". Not the system `Stepper`, which on watchOS draws its
/// label as a large value and is as tall as the pad. VoiceOver reads it as
/// one adjustable value.
private struct ServingsRow: View {
    @Binding var entry: WatchQuickCaloriesEntry

    var body: some View {
        HStack(spacing: 4) {
            Button {
                entry.removeServing()
            } label: {
                Image(systemName: "minus")
            }
            .disabled(!entry.canRemoveServing)
            .frame(width: 44)
            .accessibilityIdentifier("watch-quick-servings-less")
            Text(entry.servingsText)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
            Button {
                entry.addServing()
            } label: {
                Image(systemName: "plus")
            }
            .disabled(!entry.canAddServing)
            .frame(width: 44)
            .accessibilityIdentifier("watch-quick-servings-more")
        }
        .buttonStyle(PadKeyStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Servings")
        .accessibilityValue(entry.servingsText)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: entry.addServing()
            case .decrement: entry.removeServing()
            @unknown default: break
            }
        }
        .accessibilityIdentifier("watch-quick-servings")
    }
}

/// A pad key: a rounded rectangle as wide as its column, shorter than the
/// system's bordered button so the pad fits. Log is the prominent one, in
/// the green of the Log page's "Logged".
private struct PadKeyStyle: ButtonStyle {
    var isProminent = false

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 9, style: .continuous)
        configuration.label
            .font(.system(isProminent ? .headline : .title3, design: .rounded).weight(isProminent ? .semibold : .medium))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(isProminent ? AnyShapeStyle(.green) : AnyShapeStyle(.primary))
            // 32 points: three rows and the energy then fit a 40 mm watch.
            .frame(maxWidth: .infinity, minHeight: 32)
            .background(isProminent ? AnyShapeStyle(Color.green.opacity(0.3)) : AnyShapeStyle(.quaternary), in: shape)
            .contentShape(shape)
            .opacity(isEnabled ? (configuration.isPressed ? 0.6 : 1) : 0.4)
    }
}
