import SwiftUI

extension View {
    /// Under `-ui-testing`, `-ui-test-appearance dark` forces dark mode, so
    /// UI tests can screenshot it. The simulator's and the Mac runner's
    /// system appearance settings don't reliably reach the app.
    func uiTestAppearance() -> some View {
        preferredColorScheme(UITestAppearance.colorScheme)
    }
}

enum UITestAppearance {
    static let argument = "-ui-test-appearance"

    static let colorScheme: ColorScheme? = {
        let arguments = ProcessInfo.processInfo.arguments
        guard arguments.contains(AppStore.uiTestingArgument),
              let index = arguments.firstIndex(of: argument),
              arguments.indices.contains(index + 1)
        else { return nil }
        return arguments[index + 1] == "dark" ? .dark : .light
    }()
}
