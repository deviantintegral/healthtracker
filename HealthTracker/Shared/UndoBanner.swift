import SwiftUI

/// An Undo banner's offer, after a delete or destructive edit: "Deleted
/// Oikos Yogurt".
struct UndoOffer: Identifiable, Hashable {
    let id = UUID()
    let message: String
    var systemImage = "trash"

    /// Names the undo the edit just made registered, and returns the banner
    /// that offers it on iOS. Returns `nil` on macOS (Edit > Undo shows the
    /// name instead) and when the edit registered no undo of its own (an
    /// empty edit or a failed save), so Undo can't reverse an older change.
    ///
    /// Call it straight after `ModelContext.edit(undoManager:_:)`, with the
    /// same undo manager.
    @MainActor
    static func after(
        actionName: String,
        message: String,
        undoManager: UndoManager?,
        systemImage: String = "trash"
    ) -> UndoOffer? {
        guard let undoManager else { return nil }
        undoManager.setActionName(actionName)
        #if os(iOS)
        guard undoManager.registeredUndo(named: actionName) else { return nil }
        AccessibilityNotification.Announcement(message).post()
        return UndoOffer(message: message, systemImage: systemImage)
        #else
        return nil
        #endif
    }
}

extension UndoManager {
    /// Whether the top of the stack is an undo named `actionName`: true
    /// straight after an edit that registered one and was given that name.
    func registeredUndo(named actionName: String) -> Bool {
        canUndo && undoActionName == actionName
    }
}

extension View {
    /// Shows `offer` as a banner at the bottom of the screen on iOS, with
    /// Undo and Dismiss. Undo calls `undo()` on `undoManager`, the one the
    /// edit was recorded on. The banner goes on Undo, Dismiss, when the
    /// screen goes away, and as soon as `undoManager` changes in any other
    /// way (`expiresOnUndoChange(of:)`), so Undo only ever undoes its own
    /// change. On macOS it does nothing: Edit > Undo names the change.
    func undoBanner(_ offer: Binding<UndoOffer?>, undoManager: UndoManager?) -> some View {
        modifier(UndoBannerModifier(offer: offer, undoManager: undoManager))
    }
}

private struct UndoBannerModifier: ViewModifier {
    @Binding var offer: UndoOffer?
    let undoManager: UndoManager?

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .overlay(alignment: .bottom) {
                if let shown = offer {
                    ActionBanner(
                        message: shown.message,
                        systemImage: shown.systemImage,
                        actionTitle: "Undo",
                        identifiers: ("undo-banner", "undo-banner-undo", "undo-banner-dismiss")
                    ) {
                        offer = nil
                        undoManager?.undo()
                    } dismiss: {
                        offer = nil
                    }
                    .expiresOnUndoChange(of: undoManager) {
                        if offer == shown { offer = nil }
                    }
                    .padding()
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.default, value: offer)
            .onDisappear { offer = nil }
        #else
        content
        #endif
    }
}
