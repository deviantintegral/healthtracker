import SwiftUI

extension View {
    /// Gives an icon-only control a hit area of at least 44 × 44 points on
    /// iPhone and iPad, where a glyph alone is smaller than a fingertip.
    /// The Mac has a pointer, and the frame would bloat its rows, so there
    /// the whole glyph's rectangle takes clicks and nothing grows.
    ///
    /// Apply it to the button's label, after `.labelStyle(.iconOnly)`: a
    /// button takes taps where its label is, so a frame around the button
    /// itself wouldn't enlarge that. Toolbar items don't need it; the
    /// system sizes them.
    func minimumHitTarget() -> some View {
        #if os(iOS)
        frame(minWidth: 44, minHeight: 44)
            .contentShape(.rect)
        #else
        contentShape(.rect)
        #endif
    }
}
