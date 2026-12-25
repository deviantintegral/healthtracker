import SwiftUI

/// A backup action requested from the File menu or Settings > Backup & Restore.
enum DataAction: String, Identifiable {
    case exportBackup
    case exportCSV
    case restoreBackup
    case restorePrevious
    case freshStart

    var id: Self { self }
}

extension FocusedValues {
    /// Set by the focused window; a command sets it to start that action
    /// there, so the save or open panel appears on that window.
    @Entry var dataAction: Binding<DataAction?>?
}

/// File menu: Export Backup… (⇧⌘E), Export as CSV… (⌥⇧⌘E), Restore from
/// Backup…, Restore Previous Data… and Fresh Start…. The restores and Fresh
/// Start deliberately have no shortcut: they're rare and replace all data
/// (the recorded exception to the shortcut rule).
struct DataCommands: Commands {
    @FocusedValue(\.dataAction) private var dataAction
    @FocusedValue(\.openForms) private var openForms

    var body: some Commands {
        CommandGroup(replacing: .importExport) {
            Button("Export Backup…") { openForms.ifNoFormIsOpen { dataAction?.wrappedValue = .exportBackup } }
                .keyboardShortcut("e", modifiers: [.command, .shift])
                .disabled(dataAction == nil)
            Button("Export as CSV…") { openForms.ifNoFormIsOpen { dataAction?.wrappedValue = .exportCSV } }
                .keyboardShortcut("e", modifiers: [.command, .shift, .option])
                .disabled(dataAction == nil)
            Divider()
            Button("Restore from Backup…") { openForms.ifNoFormIsOpen { dataAction?.wrappedValue = .restoreBackup } }
                .disabled(dataAction == nil)
            Button("Restore Previous Data…") { openForms.ifNoFormIsOpen { dataAction?.wrappedValue = .restorePrevious } }
                .disabled(dataAction == nil)
            Button("Fresh Start…") { openForms.ifNoFormIsOpen { dataAction?.wrappedValue = .freshStart } }
                .disabled(dataAction == nil)
        }
    }
}
