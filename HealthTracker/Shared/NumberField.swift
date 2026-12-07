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
        // Typing sets `value` in the binding's setter, not in
        // `onChange(of: text)`, so `value` is never behind the text. Fast
        // typing could otherwise lose a keystroke: when the
        // `onChange(of: value)` below ran for "200", the text was already
        // "2000", so it was put back to "200".
        TextField(title, text: Binding(get: { text }, set: typed))
            .multilineTextAlignment(.trailing)
            .labelsHidden()
            #if os(iOS)
            .keyboardType(.decimalPad)
            #endif
            .onAppear { text = format(value) }
            .onChange(of: value) {
                // Reflect outside changes (a unit switch, a reset) without
                // fighting the user's typing. Compares with `value` as it is
                // now, not the change's new value, which can be a keystroke
                // behind.
                if !Self.same(parse(text), value) { text = format(value) }
            }
    }

    private func typed(_ newText: String) {
        text = newText
        // Text matching the shown value (the field echoing what `onAppear`
        // or an outside change set) is rounded for display; don't store
        // the rounding.
        guard newText != format(value) else { return }
        let parsed = parse(newText)
        if !Self.same(parsed, value) { value = parsed }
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
