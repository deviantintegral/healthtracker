import Combine
import SwiftUI

/// A short confirmation at the bottom of a list, with one action and a
/// dismiss button: Log Again's "Added to today's Breakfast" with Show Today,
/// Add Food's "Logged Oats" with Undo, and the Log's "Deleted Banana" with
/// Undo.
///
/// It never times out. It has a button, so someone using VoiceOver or
/// Switch Control can take longer than any fixed time to reach it. It goes
/// when the user acts on it, dismisses it, or the screen replaces it.
struct ActionBanner: View {
    let message: String
    var systemImage = "checkmark.circle.fill"
    let actionTitle: LocalizedStringKey
    /// Identifiers for the message, the action and the dismiss button.
    let identifiers: (message: String, action: String, dismiss: String)
    let action: () -> Void
    let dismiss: () -> Void

    var body: some View {
        // One row when it fits, else the message above the buttons, so
        // nothing truncates at larger text sizes.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                label
                actionButton
                dismissButton
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.regularMaterial, in: .capsule)
            VStack(alignment: .leading, spacing: 8) {
                label
                HStack(spacing: 12) {
                    actionButton
                    Spacer(minLength: 0)
                    dismissButton
                }
            }
            .padding(16)
            .background(.regularMaterial, in: .rect(cornerRadius: 20))
        }
        .shadow(radius: 4, y: 2)
        .accessibilityElement(children: .contain)
    }

    /// One element that reads the message, without the symbol's name.
    private var label: some View {
        Label {
            Text(message)
        } icon: {
            Image(systemName: systemImage)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifiers.message)
    }

    private var actionButton: some View {
        Button(actionTitle, action: action)
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier(identifiers.action)
    }

    private var dismissButton: some View {
        Button(action: dismiss) {
            Label("Dismiss", systemImage: "xmark")
                .labelStyle(.iconOnly)
                .minimumHitTarget()
        }
        .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
            .help("Dismiss")
            .accessibilityIdentifier(identifiers.dismiss)
    }
}

extension View {
    /// Calls `expire` as soon as `undoManager` opens another undo group,
    /// undoes or redoes, so an Undo banner can only ever undo its own
    /// change. Apply it to a banner shown after its change was made: the
    /// change's own group is already open by then.
    func expiresOnUndoChange(of undoManager: UndoManager?, perform expire: @escaping () -> Void) -> some View {
        onReceive(UndoChanges.publisher(for: undoManager)) { _ in expire() }
    }
}

private enum UndoChanges {
    static func publisher(for undoManager: UndoManager?) -> AnyPublisher<Notification, Never> {
        guard let undoManager else { return Empty().eraseToAnyPublisher() }
        let center = NotificationCenter.default
        return Publishers.Merge3(
            center.publisher(for: .NSUndoManagerDidOpenUndoGroup, object: undoManager),
            center.publisher(for: .NSUndoManagerDidUndoChange, object: undoManager),
            center.publisher(for: .NSUndoManagerDidRedoChange, object: undoManager)
        )
        .eraseToAnyPublisher()
    }
}
