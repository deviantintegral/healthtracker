import Combine
import SwiftUI

extension View {
    /// Runs `action` on the main thread when the calendar day changes: at
    /// midnight, on a time zone change, or when the app resumes on a later
    /// day.
    func onDayChange(perform action: @escaping () -> Void) -> some View {
        onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            action()
        }
    }
}
