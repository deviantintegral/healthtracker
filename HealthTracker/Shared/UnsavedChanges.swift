import SwiftUI

extension View {
    /// Guards a form's unsaved changes: while `isDirty`, the sheet can't be
    /// swiped away, and the form's Cancel (`\.cancelEditing`) asks
    /// "Discard Changes" or "Keep Editing" before closing. A clean form
    /// closes at once. Escape on the Mac presses Cancel (it's the
    /// `cancellationAction`), so it asks too.
    ///
    /// Apply it to the sheet's root view, outside its `NavigationStack`, so
    /// `interactiveDismissDisabled` takes effect. Use it on forms that hold
    /// more than a value or two: the food form, the recipe editor, scan
    /// review and recipe import.
    ///
    /// - Parameters:
    ///   - title: the question, naming what's lost: "Discard this new
    ///     food?"
    ///   - message: what else is lost, when the title doesn't say.
    ///   - discard: closes the form; the sheet's `dismiss` by default.
    func guardsUnsavedChanges(
        _ isDirty: Bool,
        title: String,
        message: String? = nil,
        discard: (() -> Void)? = nil
    ) -> some View {
        modifier(UnsavedChangesGuard(isDirty: isDirty, title: title, message: message, discard: discard))
    }
}

/// The Cancel action of a form inside `guardsUnsavedChanges`: closes it, or
/// asks first when it has unsaved changes.
struct CancelEditingAction {
    let cancel: () -> Void

    func callAsFunction() { cancel() }
}

extension EnvironmentValues {
    /// Set by `guardsUnsavedChanges`; `nil` outside one.
    @Entry var cancelEditing: CancelEditingAction?
}

private struct UnsavedChangesGuard: ViewModifier {
    let isDirty: Bool
    let title: String
    let message: String?
    let discard: (() -> Void)?

    @Environment(\.dismiss) private var dismiss
    @State private var confirming = false

    func body(content: Content) -> some View {
        content
            .environment(\.cancelEditing, CancelEditingAction {
                if isDirty {
                    confirming = true
                } else {
                    close()
                }
            })
            .interactiveDismissDisabled(isDirty)
            .confirmationDialog(title, isPresented: $confirming, titleVisibility: .visible) {
                Button("Discard Changes", role: .destructive) { close() }
                    .accessibilityIdentifier("discard-changes")
                Button("Keep Editing", role: .cancel) {}
                    .accessibilityIdentifier("keep-editing")
            } message: {
                if let message {
                    Text(message)
                }
            }
            // Cancel is a toolbar button that sets `confirming`; see
            // `observes(_:)` (issue #34).
            .observes(confirming)
    }

    private func close() {
        if let discard {
            discard()
        } else {
            dismiss()
        }
    }
}

/// A guarded form's Cancel button: `\.cancelEditing` inside
/// `guardsUnsavedChanges`, else a plain dismiss.
struct CancelButton: View {
    var identifier: String?

    @Environment(\.cancelEditing) private var cancelEditing
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if let identifier {
            button.accessibilityIdentifier(identifier)
        } else {
            button
        }
    }

    private var button: some View {
        Button("Cancel") {
            if let cancelEditing {
                cancelEditing()
            } else {
                dismiss()
            }
        }
    }
}
