import SwiftUI

/// A text field for an optional number that updates its binding on every
/// keystroke (a formatted `TextField` only does so on commit), so Save
/// buttons enable as soon as a valid number is typed. Parses and formats
/// with the current locale. Empty or unparseable text means `nil`.
struct NumberField: View {
    let title: LocalizedStringKey
    @Binding var value: Double?
    var maximumFractionDigits = 2

    @State private var text = ""

    var body: some View {
        TextField(title, text: $text)
            .multilineTextAlignment(.trailing)
            .labelsHidden()
            #if os(iOS)
            .keyboardType(.decimalPad)
            #endif
            .onAppear { text = format(value) }
            .onChange(of: text) { _, newText in
                // Text the field set itself (on appear or after an outside
                // change) is rounded for display; don't store the rounding.
                guard newText != format(value) else { return }
                let parsed = parse(newText)
                if !Self.same(parsed, value) { value = parsed }
            }
            .onChange(of: value) { _, newValue in
                // Reflect outside changes (a unit switch, a reset) without
                // fighting the user's typing.
                if !Self.same(parse(text), newValue) { text = format(newValue) }
            }
    }

    /// Equal within rounding, so unit conversions (kJ to kcal and back)
    /// don't rewrite what the user is typing.
    private static func same(_ a: Double?, _ b: Double?) -> Bool {
        switch (a, b) {
        case (nil, nil): true
        case let (a?, b?): abs(a - b) <= 1e-9 * max(1, abs(b))
        default: false
        }
    }

    private func parse(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        return try? Double(trimmed, format: .number)
    }

    private func format(_ value: Double?) -> String {
        value?.formatted(.number.precision(.fractionLength(0...maximumFractionDigits)).grouping(.never)) ?? ""
    }
}
