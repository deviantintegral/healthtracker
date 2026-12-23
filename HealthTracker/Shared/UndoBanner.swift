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
    /// same undo manager, in the same event: a registration opens an undo
    /// group that stays open until the event ends (`groupsByEvent`), so an
    /// open group says the edit registered one. Without one, nothing is
    /// named either, as naming would rename an older change.
    @MainActor
    static func after(
        actionName: String,
        message: String,
        undoManager: UndoManager?,
        systemImage: String = "trash"
    ) -> UndoOffer? {
        guard let undoManager, undoManager.groupingLevel > 0 else { return nil }
        undoManager.setActionName(actionName)
        #if os(iOS)
        AccessibilityNotification.Announcement(message).post()
        return UndoOffer(message: message, systemImage: systemImage)
        #else
        return nil
        #endif
    }
}

extension View {
    /// Shows `offer` as a banner at the bottom of the screen on iOS, with
    /// Undo, which calls `undo()` on `undoManager`, the one the edit was
    /// recorded on. The banner goes on Undo, by itself or on a swipe down
    /// (`ActionBanner`), when the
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
                        id: shown.id,
                        message: shown.message,
                        systemImage: shown.systemImage,
                        actionTitle: "Undo",
                        identifiers: ("undo-banner", "undo-banner-undo")
                    ) {
                        offer = nil
                        undoManager?.undo()
                    } dismiss: {
                        if offer == shown { offer = nil }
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
