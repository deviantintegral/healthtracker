import SwiftUI

/// An optional date setting, such as Birth Date or Target Date, that is
/// stored only once the user picks a date. Unset, the row shows Add; set, it
/// shows the date. Either opens a picker (a sheet with a wheel on iPhone and
/// iPad, a popover with a date field on the Mac) that writes nothing until
/// Done, and offers Remove when a date is set. The row keeps no stored value:
/// `onSave` receives the picked date, or `nil` for Remove, and the caller
/// writes it in one undoable edit.
///
/// Accessibility identifiers: `<identifier>` (the set date), `<identifier>Add`,
/// `<identifier>Done`, `<identifier>Cancel` and `<identifier>Remove`.
struct OptionalDateRow: View {
    let title: LocalizedStringKey
    /// "Remove Birth Date" or "Remove Target Date".
    let removeTitle: LocalizedStringKey
    let value: Date?
    let range: ClosedRange<Date>
    /// Where the picker starts when no date is set. Never stored by itself.
    let draftDefault: Date
    let identifier: String
    let onSave: (Date?) -> Void

    @State private var isPicking = false
    /// The date being picked: written only on Done.
    @State private var draft = Date.now

    var body: some View {
        LabeledContent(title) {
            if let value {
                Button(value.formatted(date: .abbreviated, time: .omitted)) { open() }
                    .accessibilityLabel(title)
                    .accessibilityValue(value.formatted(date: .long, time: .omitted))
                    .accessibilityIdentifier(identifier)
            } else {
                Button("Add") { open() }
                    .accessibilityLabel(Text("Add \(Text(title))"))
                    .accessibilityIdentifier("\(identifier)Add")
            }
        }
        #if os(iOS)
        .sheet(isPresented: $isPicking) {
            NavigationStack {
                Form {
                    DatePicker(title, selection: $draft, in: range, displayedComponents: .date)
                        .datePickerStyle(.wheel)
                        .labelsHidden()
                        .frame(maxWidth: .infinity)
                        .accessibilityIdentifier("\(identifier)Picker")
                    if value != nil {
                        Button(removeTitle, role: .destructive) { finish(nil) }
                            .accessibilityIdentifier("\(identifier)Remove")
                    }
                }
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") { isPicking = false }
                            .accessibilityIdentifier("\(identifier)Cancel")
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { finish(draft) }
                            .accessibilityIdentifier("\(identifier)Done")
                    }
                }
            }
            .presentationDetents([.medium, .large])
        }
        #else
        .popover(isPresented: $isPicking, arrowEdge: .trailing) {
            VStack(alignment: .leading, spacing: 12) {
                DatePicker(title, selection: $draft, in: range, displayedComponents: .date)
                    .datePickerStyle(.field)
                    .accessibilityIdentifier("\(identifier)Picker")
                HStack {
                    if value != nil {
                        Button(removeTitle, role: .destructive) { finish(nil) }
                            .accessibilityIdentifier("\(identifier)Remove")
                    }
                    Spacer()
                    Button("Cancel") { isPicking = false }
                        .keyboardShortcut(.cancelAction)
                        .accessibilityIdentifier("\(identifier)Cancel")
                    Button("Done") { finish(draft) }
                        .keyboardShortcut(.defaultAction)
                        .accessibilityIdentifier("\(identifier)Done")
                }
            }
            .padding()
            .frame(minWidth: 320)
        }
        #endif
    }

    private func open() {
        draft = min(max(value ?? draftDefault, range.lowerBound), range.upperBound)
        isPicking = true
    }

    private func finish(_ date: Date?) {
        isPicking = false
        onSave(date)
    }
}

#Preview {
    Form {
        OptionalDateRow(
            title: "Birth Date", removeTitle: "Remove Birth Date", value: nil,
            range: Date.distantPast...Date.now, draftDefault: .now, identifier: "preview"
        ) { _ in }
    }
}
