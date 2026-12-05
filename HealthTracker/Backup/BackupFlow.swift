import HealthCore
import HealthStore
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

extension View {
    /// Runs the backup actions requested through `request`: the save and
    /// open panels, the restore and Fresh Start confirmations and the result
    /// messages, all presented on this view's window.
    func backupFlow(request: Binding<DataAction?>) -> some View {
        modifier(BackupFlow(request: request))
    }
}

extension Notification.Name {
    /// Posted after a restore or Fresh Start, so every window clears its
    /// undo stack and Settings > Data can show the new safety backup.
    static let healthTrackerDataRestored = Notification.Name("HealthTrackerDataRestored")
}

/// A backup chosen for restore, waiting for confirmation.
struct PendingRestore: Identifiable {
    enum Source {
        case file(name: String)
        case previousData
    }

    let id = UUID()
    /// What can be restored: the chosen file, or every safety copy, newest
    /// first.
    let choices: [HealthBackup]
    let source: Source

    init(file backup: HealthBackup, name: String) {
        choices = [backup]
        source = .file(name: name)
    }

    init(safetyCopies: [HealthBackup]) {
        choices = safetyCopies
        source = .previousData
    }
}

/// A message shown after an action, with what to do next.
struct BackupMessage: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

private struct BackupFlow: ViewModifier {
    @Binding var request: DataAction?
    @Environment(\.modelContext) private var modelContext
    @Environment(\.undoManager) private var undoManager
    #if os(iOS)
    /// Optional: previews and the Mac have no coordinator.
    @Environment(HealthSyncCoordinator.self) private var healthSync: HealthSyncCoordinator?
    #endif

    @State private var exportFile: BackupFile?
    @State private var exportFileName = ""
    @State private var exporterShown = false
    @State private var importKind: ImportKind?
    @State private var pendingRestore: PendingRestore?
    @State private var confirmingFreshStart = false
    @State private var message: BackupMessage?

    private enum ImportKind {
        case backup
        case csvFolder
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: request) { _, action in
                guard let action else { return }
                request = nil
                Task { await perform(action) }
            }
            // Read the presentation state in the body: on macOS, state that
            // is only passed on as a binding may not re-render the view, so
            // the panel or sheet never appears (issue #34).
            .observes(exporterShown)
            .observes(pendingRestore?.id)
            .observes(confirmingFreshStart)
            // A restore or Fresh Start replaces every record, so earlier undo steps would
            // act on data that no longer exists. Every window clears its own.
            .onReceive(NotificationCenter.default.publisher(for: .healthTrackerDataRestored)) { _ in
                undoManager?.removeAllActions()
            }
            .fileExporter(
                isPresented: $exporterShown,
                document: exportFile,
                contentType: .json,
                defaultFilename: exportFileName
            ) { result in
                exportFile = nil
                switch result {
                case .success(let url):
                    message = BackupMessage(
                        title: String(localized: "Backup Exported"),
                        message: String(localized: "Saved “\(url.lastPathComponent)”. Keep it somewhere safe, such as iCloud Drive or another disk.")
                    )
                case .failure:
                    message = Self.exportFailed
                }
            }
            .fileImporter(
                isPresented: Binding(get: { importKind != nil }, set: { if !$0 { importKind = nil } }),
                allowedContentTypes: importKind == .csvFolder ? [.folder] : [.json]
            ) { result in
                let kind = importKind
                importKind = nil
                guard case .success(let url) = result else { return }
                Task {
                    switch kind {
                    case .csvFolder: await exportCSV(to: url)
                    case .backup: openBackup(at: url)
                    case nil: break
                    }
                }
            }
            .sheet(item: $pendingRestore) { pending in
                RestoreSheet(pending: pending, restore: restore)
            }
            .alert("Erase All Data?", isPresented: $confirmingFreshStart) {
                Button("Erase All Data", role: .destructive) {
                    Task { await freshStart() }
                }
                .accessibilityIdentifier("fresh-start-confirm")
                Button("Cancel", role: .cancel) {}
            } message: {
                Text(freshStartWarning)
            }
            .alert(
                message?.title ?? "",
                isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } }),
                presenting: message
            ) { _ in
                Button("OK") {}
                    .accessibilityIdentifier("backup-message-ok")
            } message: { message in
                Text(message.message)
            }
    }

    // MARK: Actions

    private func perform(_ action: DataAction) async {
        switch action {
        case .exportBackup:
            await exportBackup()
        case .exportCSV:
            if let folder = BackupFiles.uiTestFolder {
                await exportCSV(to: folder)
            } else {
                importKind = .csvFolder
            }
        case .restoreBackup:
            if let folder = BackupFiles.uiTestFolder {
                if let url = BackupFiles.newestBackup(in: folder) { openBackup(at: url) }
            } else {
                importKind = .backup
            }
        case .restorePrevious:
            let copies = BackupFiles.safetyBackups.copies()
            guard !copies.isEmpty else {
                message = BackupMessage(
                    title: String(localized: "No Previous Data"),
                    message: String(localized: "A safety copy of your data is saved each time you restore a backup or start fresh. There isn’t one yet.")
                )
                return
            }
            pendingRestore = PendingRestore(safetyCopies: copies.map(\.backup))
        case .freshStart:
            confirmingFreshStart = true
        }
    }

    /// What Fresh Start erases and how to get it back, with what it does to
    /// Apple Health and the user's other devices where that applies.
    private var freshStartWarning: String {
        var lines = [
            String(localized: "This erases every food, recipe and meal you’ve logged, the weights you entered, your calorie goals and your Active Energy."),
            String(localized: "A safety copy is saved first. Restore Previous Data brings it all back."),
        ]
        #if os(iOS)
        if healthSync?.isConnected == true {
            lines.append(String(localized: "The food and weights HealthTracker wrote to Apple Health are removed from Health too. Weights from other apps stay, and Active Energy is read again from Health."))
        }
        #endif
        #if HEALTHTRACKER_CLOUDKIT
        lines.append(String(localized: "Your data is erased on your other devices signed in to iCloud too."))
        #endif
        return lines.joined(separator: "\n\n")
    }

    /// Fresh Start, after confirmation. Saves pending edits first, so the
    /// safety copy has them. As with a restore, Edit > Undo can't reverse
    /// it; Restore Previous Data can.
    private func freshStart() async {
        try? modelContext.save()
        do {
            try await service().freshStart()
            NotificationCenter.default.post(name: .healthTrackerDataRestored, object: nil)
            message = BackupMessage(title: String(localized: "Fresh Start"), message: Self.freshStartDone)
        } catch BackupServiceError.safetyBackupFailed {
            message = BackupMessage(
                title: String(localized: "Couldn’t Start Fresh"),
                message: String(localized: "HealthTracker couldn’t save a safety copy of your data, so nothing was erased. Check that your device has free space, then try again.")
            )
        } catch {
            message = BackupMessage(
                title: String(localized: "Couldn’t Start Fresh"),
                message: String(localized: "Nothing was erased. Try again.")
            )
        }
    }

    private static var freshStartDone: String {
        #if os(macOS)
        String(localized: "Your data has been erased. To get it back, choose File > Restore Previous Data….")
        #else
        String(localized: "Your data has been erased. To get it back, tap Restore next to Previous Data in Settings > Data.")
        #endif
    }

    private func exportBackup() async {
        do {
            let backup = try await service().export()
            guard !backup.summary.isEmpty else {
                message = Self.nothingToExport
                return
            }
            let data = try HealthBackupCodec.encode(backup)
            if let folder = BackupFiles.uiTestFolder {
                let name = try BackupFiles.writeBackup(data, to: folder)
                message = BackupMessage(title: String(localized: "Backup Exported"), message: String(localized: "Saved “\(name)”."))
            } else {
                exportFileName = BackupFiles.backupFileName()
                exportFile = BackupFile(data: data)
                exporterShown = true
            }
        } catch {
            message = Self.exportFailed
        }
    }

    private func exportCSV(to folder: URL) async {
        do {
            let backup = try await service().export()
            guard !backup.summary.isEmpty else {
                message = Self.nothingToExport
                return
            }
            let names = try BackupFiles.writeCSVs(backup, to: folder)
            message = BackupMessage(
                title: String(localized: "CSV Files Exported"),
                message: String(localized: "Saved \(names.map { "“\($0)”" }.formatted(.list(type: .and))) in “\(folder.lastPathComponent)”.")
            )
        } catch {
            message = Self.exportFailed
        }
    }

    private func openBackup(at url: URL) {
        let name = url.lastPathComponent
        let data: Data
        do {
            data = try BackupFiles.read(url)
        } catch {
            message = BackupMessage(
                title: String(localized: "Couldn’t Open the File"),
                message: String(localized: "HealthTracker couldn’t read “\(name)”. If it’s in iCloud Drive, make sure it has downloaded, then try again.")
            )
            return
        }
        do {
            let decoded = try HealthBackupCodec.decode(data)
            pendingRestore = PendingRestore(file: decoded.backup, name: name)
        } catch HealthBackupError.newerVersion {
            message = BackupMessage(
                title: String(localized: "Update HealthTracker First"),
                message: String(localized: "“\(name)” was saved by a newer version of HealthTracker, in a format this version can’t read. Update HealthTracker, then restore it.")
            )
        } catch HealthBackupError.damaged {
            message = BackupMessage(
                title: String(localized: "Backup Is Damaged"),
                message: String(localized: "“\(name)” is a HealthTracker backup, but parts of it are missing or damaged, so it can’t be restored. Try another backup.")
            )
        } catch {
            message = BackupMessage(
                title: String(localized: "Not a HealthTracker Backup"),
                message: String(localized: "“\(name)” isn’t a HealthTracker backup. Choose a .json file saved with Export Backup.")
            )
        }
    }

    /// Restores `backup` (the sheet calls this after confirmation). Saves
    /// pending edits first, and afterwards clears undo: a restore can't be
    /// undone with Edit > Undo, only with Restore Previous Data.
    private func restore(_ backup: HealthBackup) async throws -> HealthBackup.Summary {
        try? modelContext.save()
        let summary = try await service().restore(backup)
        NotificationCenter.default.post(name: .healthTrackerDataRestored, object: nil)
        return summary
    }

    /// A service for one operation, created off the main actor so its
    /// context works off the main queue.
    private func service() async -> BackupService {
        let container = modelContext.container
        let safetyBackups = BackupFiles.safetyBackups
        let appVersion = Bundle.main.marketingVersion
        return await Task.detached {
            BackupService(modelContainer: container, safetyBackups: safetyBackups, appVersion: appVersion)
        }.value
    }

    private static var nothingToExport: BackupMessage {
        BackupMessage(
            title: String(localized: "Nothing to Export Yet"),
            message: String(localized: "Log a meal, a food or a weight first, then export.")
        )
    }

    private static var exportFailed: BackupMessage {
        BackupMessage(
            title: String(localized: "Couldn’t Export"),
            message: String(localized: "HealthTracker couldn’t save the file. Try again, or choose another location.")
        )
    }
}
