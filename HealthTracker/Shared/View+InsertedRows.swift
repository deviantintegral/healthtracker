import SwiftUI

extension View {
    /// Makes a `List` measure the rows inserted at its top. Apply it to the
    /// list, with a value that changes whenever its rows do, such as their
    /// IDs. It does nothing on iOS.
    ///
    /// macOS 27.3's List doesn't measure the first rows inserted at its top:
    /// they keep the default 24 pt height, and what doesn't fit is cut off
    /// or covered by the next row (issue #388). It measures rows inserted
    /// with an animation, so this gives row changes one that takes no time.
    func measuresInsertedRows<Rows: Equatable>(_ rows: @autoclosure () -> Rows) -> some View {
        #if os(macOS)
        animation(.linear(duration: 0), value: rows())
        #else
        self
        #endif
    }
}
