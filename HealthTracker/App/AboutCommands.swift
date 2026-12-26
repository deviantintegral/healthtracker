#if os(macOS)
import AppKit
import SwiftUI

/// HealthTracker > About HealthTracker. Replaces the system item so the
/// panel shows the commit hash in Debug builds ("Version 0.1.0
/// (abc1234-dirty)"). Release builds have no hash and get the standard
/// panel unchanged, which shows the build number itself. No shortcut, by
/// macOS convention (a recorded exception in AGENTS.md).
struct AboutCommands: Commands {
    var body: some Commands {
        CommandGroup(replacing: .appInfo) {
            Button("About HealthTracker") {
                let bundle = Bundle.main
                if bundle.displaysCommit {
                    // An empty build number drops the "(build)" bracket the
                    // panel would add after the version.
                    NSApplication.shared.orderFrontStandardAboutPanel(options: [
                        .applicationVersion: bundle.displayVersion,
                        .version: "",
                    ])
                } else {
                    NSApplication.shared.orderFrontStandardAboutPanel(options: [:])
                }
            }
        }
    }
}
#endif
