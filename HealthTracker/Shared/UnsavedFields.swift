import SwiftUI

/// The number fields on screen that hold a typed value they haven't saved.
///
/// The welcome's fields have no Save button: each saves when it loses focus,
/// on Return and when its page closes. So a number typed just before Skip or
/// Skip Setup was saved as the welcome closed, though the button said it
/// would be skipped (issue #346). The welcome puts one of these in the
/// environment. Its fields report to it (`reportsUnsavedField`), so Skip can
/// ask first, and they check `savesFields` before saving, so nothing is
/// saved while it asks or after Skip is confirmed.
///
/// Settings has none, so the same fields save there as before.
@MainActor @Observable
final class UnsavedFields {
    enum Field: Hashable {
        case currentWeight, height, goalWeight, dailyGoal
    }

    private enum Saving {
        /// Fields save as usual.
        case on
        /// Skip is asking. Showing the question can take focus from a field,
        /// which must not save its value before the answer.
        case held
        /// Skip was confirmed: nothing more is saved, and the welcome closes.
        case off
    }

    private var fields: Set<Field> = []
    private var saving = Saving.on

    /// Whether no field holds a typed, unsaved value.
    var isEmpty: Bool { fields.isEmpty }

    /// Whether fields may save. A field's save does nothing while this is
    /// false.
    var savesFields: Bool { saving == .on }

    func set(_ field: Field, unsaved: Bool) {
        // Only a real change, so reporting the same state doesn't redraw
        // the views that read `isEmpty`.
        guard fields.contains(field) != unsaved else { return }
        if unsaved {
            fields.insert(field)
        } else {
            fields.remove(field)
        }
    }

    /// Stops saves while Skip asks.
    func hold() {
        if saving == .on { saving = .held }
    }

    /// Cancel: saving resumes. A field that lost focus to the question saves
    /// then, as it would have.
    func release() {
        if saving == .held { saving = .on }
    }

    /// Skip was confirmed: typed values are thrown away.
    func discard() {
        saving = .off
    }
}

extension View {
    /// Reports a self-saving number field to the host's `UnsavedFields` (the
    /// welcome; a no-op elsewhere). Put it on the field's row, beside the
    /// row's own `onDisappear` save, never on a `Section`: a Section's
    /// modifiers apply to its header and footer too, which scroll in and out.
    ///
    /// - Parameters:
    ///   - isUnsaved: whether `save` would write what the field holds now.
    ///   - isFocused: whether the field has the keyboard.
    ///   - save: the field's save, called when saving resumes after Skip's
    ///     question was cancelled and the field no longer has focus.
    func reportsUnsavedField(
        _ field: UnsavedFields.Field, isUnsaved: Bool, isFocused: Bool, save: @escaping () -> Void
    ) -> some View {
        modifier(UnsavedFieldReport(field: field, isUnsaved: isUnsaved, isFocused: isFocused, save: save))
    }
}

private struct UnsavedFieldReport: ViewModifier {
    let field: UnsavedFields.Field
    let isUnsaved: Bool
    let isFocused: Bool
    let save: () -> Void

    @Environment(UnsavedFields.self) private var unsavedFields: UnsavedFields?

    func body(content: Content) -> some View {
        content
            .onChange(of: isUnsaved, initial: true) {
                unsavedFields?.set(field, unsaved: isUnsaved)
            }
            // The row left the screen, and its own `onDisappear` saved it.
            .onDisappear {
                unsavedFields?.set(field, unsaved: false)
            }
            .onChange(of: unsavedFields?.savesFields ?? true) { _, saves in
                if saves, !isFocused { save() }
            }
    }
}
