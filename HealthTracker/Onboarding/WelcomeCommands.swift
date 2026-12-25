import SwiftUI

/// Help > Show Welcome and Tips Again, on macOS and in the iPad menu bar. It
/// has no shortcut: Help items conventionally have none (a recorded exception
/// to the shortcut rule). It only sets the request; the frontmost window
/// claims it, so it is disabled while that window shows a form. It changes no data, so it needs no undo.
struct WelcomeCommands: Commands {
    @FocusedValue(\.showsForm) private var showsForm

    var body: some Commands {
        CommandGroup(after: .help) {
            Button("Show Welcome and Tips Again") {
                Onboarding.shared?.showWelcomeAndTipsAgain()
            }
            .disabled(showsForm == true)
        }
    }
}
