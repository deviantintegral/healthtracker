import SwiftUI

/// A slim horizontal bar filled to `fraction` (0…1), in the tint colour, or
/// grey when the amount isn't settled.
///
/// Drawn with shapes rather than `ProgressView`: a linear progress view's
/// ideal width depends on its container, and inside `ViewThatFits` (Today's
/// figures) that made the Mac's layout loop when the fill changed, hanging
/// the main thread. The fill is a scale effect, so the bar's own size never
/// depends on it.
struct ShareBar: View {
    let fraction: Double
    /// `false` for a lower bound that doesn't say where the day stands.
    var isSettled = true

    var body: some View {
        Capsule()
            .fill(.quaternary)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(isSettled ? AnyShapeStyle(.tint) : AnyShapeStyle(Color.gray))
                    .scaleEffect(x: min(max(fraction, 0), 1), anchor: .leading)
            }
            .frame(height: 6)
            .frame(maxWidth: .infinity)
    }
}
