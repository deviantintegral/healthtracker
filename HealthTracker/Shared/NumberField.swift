import HealthCore
import SwiftUI

/// A text field for an optional number that updates its binding on every
/// keystroke (a formatted `TextField` only does so on commit), so Save
/// buttons enable as soon as a valid number is typed. Parses and formats
/// with the current locale. Empty or unparseable text means `nil`.
///
/// It takes only what `DecimalInput` accepts: one decimal separator and at
/// most `maximumFractionDigits` decimal places. A refused key is dropped,
/// and keys typed with it or just after it are kept. On iPhone and iPad it
/// selects its number when it gains focus, so typing replaces a prefilled
/// value and Delete clears it, and it puts a Done button above the keypad,
/// which has no Return key.
struct NumberField: View {
    let title: LocalizedStringKey
    @Binding var value: Double?
    var maximumFractionDigits = 2
    /// The placeholder; the title when `nil`.
    var prompt: Text?
    /// Whether the field puts Done above the keypad. A form with its own
    /// keyboard bar (the food form) turns it off.
    var showsDone = true

    @State private var text = ""
    /// What `typed` kept of a refused edit, for `onChange(of: text)` to show.
    @State private var corrected: String?
    @State private var selection: TextSelection?
    @FocusState private var isFocused: Bool

    var body: some View {
        // Typing sets `value` in the binding's setter, not in
        // `onChange(of: text)`, so `value` is never behind the text. Fast
        // typing could otherwise lose a keystroke: when the
        // `onChange(of: value)` below ran for "200", the text was already
        // "2000", so it was put back to "200".
        TextField(title, text: Binding(get: { text }, set: typed), selection: $selection, prompt: prompt)
            .multilineTextAlignment(.trailing)
            .labelsHidden()
            .focused($isFocused)
            #if os(iOS)
            .keyboardType(maximumFractionDigits > 0 ? .decimalPad : .numberPad)
            .onChange(of: isFocused) {
                // Select the number, so it can be typed over or deleted
                // wherever the tap left the cursor: in the right-aligned
                // field it often lands before the number.
                if isFocused { selectAll() }
                NumberFieldFocus.shared.isFocused = isFocused
            }
            .onDisappear {
                if isFocused { NumberFieldFocus.shared.isFocused = false }
            }
            .toolbar {
                // Only the focused field adds the button, or every number
                // field on the screen would add one.
                if isFocused, showsDone {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") { isFocused = false }
                            .accessibilityIdentifier("keyboard-done")
                    }
                }
            }
            #endif
            .onAppear { text = format(value) }
            .onChange(of: text) {
                // Show what `typed` kept of a refused edit. Setting it in
                // `typed` instead would leave the field showing the refused
                // key when that is the old text, because the state wouldn't
                // change.
                if let corrected {
                    self.corrected = nil
                    text = corrected
                }
            }
            .onChange(of: value) {
                // Reflect outside changes (a unit switch, a reset) without
                // fighting the user's typing. Compares with `value` as it is
                // now, not the change's new value, which can be a keystroke
                // behind, and with the text `typed` kept when it hasn't been
                // shown yet.
                if !Self.same(parse(corrected ?? text), value) {
                    corrected = nil
                    text = format(value)
                }
            }
    }

    private var input: DecimalInput {
        DecimalInput(locale: .current, maximumFractionDigits: maximumFractionDigits)
    }

    #if os(iOS)
    private func selectAll() {
        // UIKit places the cursor after focus arrives, so select on the
        // next turn of the run loop or the cursor replaces the selection.
        Task { @MainActor in
            guard isFocused else { return }
            selection = TextSelection(range: text.startIndex..<text.endIndex)
        }
    }
    #endif

    private func typed(_ newText: String) {
        // Drop only the keys `DecimalInput` refuses, such as a second
        // decimal separator, and keep the rest. Putting back the whole old
        // text lost keys typed just after a refused one: the field still
        // showed the refused key when the next one arrived, so that edit
        // was refused too ("3.5.2" put back to "3.5", then "5" made "3.55",
        // not "3.52").
        let kept = input.accepted(from: text, to: newText)
        corrected = kept == newText ? nil : kept
        text = newText
        store(kept)
    }

    /// Sets `value` from text the field accepts.
    private func store(_ newText: String) {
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

#if os(iOS)
/// Whether a number field has the keyboard, for `numberFieldForm()`.
@MainActor @Observable
final class NumberFieldFocus {
    static let shared = NumberFieldFocus()
    var isFocused = false
}
#endif

extension View {
    /// For a form that holds `NumberField`s. On iPhone and iPad the keypad's
    /// Done bar floats above the keyboard, outside the area the form keeps
    /// the focused row clear of, so a field low on the form ended up behind
    /// it. While a number field is focused, the form's bottom safe
    /// area grows by the bar's height, so the row scrolls clear of it.
    /// `barShown` is for a form with a keyboard bar of its own, which text
    /// fields show too.
    @ViewBuilder
    func numberFieldForm(barShown: Bool = false) -> some View {
        #if os(iOS)
        safeAreaPadding(.bottom, barShown || NumberFieldFocus.shared.isFocused ? 56 : 0)
        #else
        self
        #endif
    }
}
