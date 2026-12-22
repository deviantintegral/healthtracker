import HealthCore
import SwiftUI

/// Enter Barcode and Edit Barcode: the digits printed under a barcode, for
/// one that won't scan or was misread. HealthCore's `BarcodeEntry` checks
/// them, so only a valid barcode is ever used.
private struct BarcodeEntrySheet: View {
    /// The barcode to correct; nil enters one.
    let barcode: GTIN?
    let onUse: (GTIN) -> Void

    @State private var text: String
    /// What was wrong with the text when Use Barcode was chosen. Cleared by
    /// the next change, so nothing is flagged while typing.
    @State private var problem: String?
    @FocusState private var focused: Bool
    @Environment(\.dismiss) private var dismiss

    init(barcode: GTIN?, onUse: @escaping (GTIN) -> Void) {
        self.barcode = barcode
        self.onUse = onUse
        _text = State(initialValue: barcode?.displayCode ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Barcode") {
                        TextField("Barcode", text: $text)
                            .labelsHidden()
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                            .autocorrectionDisabled()
                            #if os(iOS)
                            .keyboardType(.numberPad)
                            #endif
                            .focused($focused)
                            .accessibilityIdentifier("barcode-entry-field")
                    }
                    if let problem {
                        Label(problem, systemImage: "exclamationmark.triangle")
                            .foregroundStyle(.red)
                            .accessibilityIdentifier("barcode-entry-message")
                    }
                } footer: {
                    Text("Enter all the digits printed under the barcode, including any small ones at each end.")
                }
            }
            .formStyle(.grouped)
            .navigationTitle(barcode == nil ? "Enter Barcode" : "Edit Barcode")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .accessibilityIdentifier("barcode-entry-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Use Barcode", action: use)
                        .keyboardShortcut(.defaultAction)
                        .disabled(text.isEmpty)
                        .accessibilityIdentifier("barcode-entry-use")
                }
            }
            .onChange(of: text) { problem = nil }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 220)
        #else
        .presentationDetents([.medium, .large])
        #endif
        .task { focused = true }
    }

    private func use() {
        switch BarcodeEntry(text) {
        case .barcode(let gtin):
            onUse(gtin)
            dismiss()
        case .notDigits:
            problem = String(localized: "A barcode has only digits.")
        case .wrongLength(let count):
            problem = String(localized: "A barcode has 8, 12, 13 or 14 digits. This has \(count).")
        case .wrongDigit:
            problem = String(localized: "A digit is wrong. Check each one against the package.")
        }
    }
}

extension View {
    /// Presents Enter Barcode, or Edit Barcode for `barcode`. `onUse` gets a
    /// new, valid barcode; it isn't called for Cancel or an unchanged
    /// barcode. Apply it once, outside any form.
    ///
    /// `afterClosing` waits until the sheet has finished closing, for a use
    /// that changes steps or closes the presenter, which must not happen
    /// under a presentation (issue #56). A form that only stores the barcode
    /// takes it at once, so a quick Save can't keep the old one.
    func barcodeEntry(
        isPresented: Binding<Bool>, editing barcode: GTIN?, afterClosing: Bool, onUse: @escaping (GTIN) -> Void
    ) -> some View {
        modifier(BarcodeEntryModifier(isPresented: isPresented, barcode: barcode, afterClosing: afterClosing, onUse: onUse))
    }
}

private struct BarcodeEntryModifier: ViewModifier {
    @Binding var isPresented: Bool
    let barcode: GTIN?
    let afterClosing: Bool
    let onUse: (GTIN) -> Void

    @State private var entered: GTIN?

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented) {
            guard let gtin = entered else { return }
            entered = nil
            onUse(gtin)
        } content: {
            BarcodeEntrySheet(barcode: barcode) { gtin in
                guard gtin != barcode else { return }
                if afterClosing { entered = gtin } else { onUse(gtin) }
            }
        }
    }
}
