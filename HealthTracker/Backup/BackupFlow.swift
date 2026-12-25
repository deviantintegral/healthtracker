import HealthCore
import HealthStore
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

extension View {
    /// Runs the backup actions requested through `request`: the save and
    /// open panels, the restore and Fresh Start confirmations and the result
    /// messages, all presented on this view's window.
    ///
    /// A backup opened from Finder or Files arrives through `openedFile`
    /// and gets the same confirmation as Restore from Backup…. It waits
    /// while `canPresentOpenedFile` is false (a form is open in the
    /// window, or something else has its turn) or while another of this flow's presentations is up, except
    /// that it replaces a restore confirmation that hasn't started.
    func backupFlow(
        request: Binding<DataAction?>,
        openedFile: Binding<URL?> = .constant(nil),
        waitingFile: Binding<URL?> = .constant(nil),
        canPresentOpenedFile: Bool = true
    ) -> some View {
        modifier(BackupFlow(request: request, openedFile: openedFile, waitingFile: waitingFile, canPresentOpenedFile: canPresentOpenedFile))
    }
}

extension Notification.Name {
    /// Posted after a restore or Fresh Start, so every window clears its
    /// undo stack and Settings > Backup & Restore can show the new safety backup.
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
    /// Whether another file could work, so the alert offers Choose Another
    /// File… instead of OK: a file that couldn’t be read, is damaged, or
    /// isn’t a backup.
    var offersAnotherFile = false
}

private struct BackupFlow: ViewModifier {
    @Binding var request: DataAction?
    @Binding var openedFile: URL?
    /// An opened file waiting for this flow's other presentations, or
    /// anything else in the window (`canPresentOpenedFile`), to close. The
    /// window holds it, so it can give the file its turn.
    @Binding var waitingFile: URL?
    let canPresentOpenedFile: Bool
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
    @State private var freshStartShown = false
    @State private var message: BackupMessage?
    /// Choose Another File… was pressed in a message: the file panel opens
    /// once the message has closed.
    @State private var choosingAnotherFile = false
    /// The opened file whose confirmation or message is on screen. Released
    /// (and its iOS Inbox copy deleted) when that closes.
    @State private var shownFile: URL?
    /// Whether the restore sheet on screen has started restoring: from then
    /// on an opened file waits instead of replacing it.
    @State private var restoreStarted = false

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
            .onAppear(perform: receiveOpenedFile)
            .onChange(of: openedFile) { receiveOpenedFile() }
            .onChange(of: pendingRestore?.id) { _, id in
                if id == nil { restoreStarted = false }
            }
            // An opened file is shown once nothing else is: after a restore,
            // Fresh Start, message or panel closes.
            .onChange(of: isPresenting) { _, presenting in
                guard !presenting else { return }
                releaseShownFile()
                chooseAnotherFileIfAsked()
                presentWaitingFile()
            }
            // The alert's button and its closing can arrive in either order.
            .onChange(of: choosingAnotherFile) { chooseAnotherFileIfAsked() }
            .onChange(of: canPresentOpenedFile) { presentWaitingFile() }
            // Read the presentation state in the body: on macOS, state that
            // is only passed on as a binding may not re-render the view, so
            // the panel or sheet never appears (issue #34).
            .observes(exporterShown)
            .observes(pendingRestore?.id)
            .observes(freshStartShown)
            .observes(message?.id)
            // Menu commands wait for these to close, as for any form.
            .countsAsOpenForm(while: isPresenting || choosingAnotherFile)
            // A restore or Fresh Start replaces every record, so earlier undo steps would
            // act on data that no longer exists. Every window clears its own.
            .onReceive(NotificationCenter.default.publisher(for: .healthTrackerDataRestored)) { _ in
                undoManager?.removeAllActions()
            }
            .fileExporter(
                isPresented: $exporterShown,
                document: exportFile,
                contentType: .healthTrackerBackup,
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
                allowedContentTypes: importKind == .csvFolder ? [.folder] : [.healthTrackerBackup, .json]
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
            .sheet(isPresented: $freshStartShown) {
                FreshStartSheet(showsHealthOption: showsHealthOption, erase: freshStart)
            }
            .alert(
                message?.title ?? "",
                isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } }),
                presenting: message
            ) { message in
                if message.offersAnotherFile {
                    Button("Choose Another File…") { choosingAnotherFile = true }
                        .accessibilityIdentifier("backup-message-choose-file")
                    Button("Cancel", role: .cancel) {}
                        .accessibilityIdentifier("backup-message-cancel")
                } else {
                    Button("OK") {}
                        .accessibilityIdentifier("backup-message-ok")
                }
            } message: { message in
                Text(message.message)
            }
    }

    // MARK: Opened files

    /// Whether any of this flow's panels, sheets or messages is up.
    private var isPresenting: Bool {
        pendingRestore != nil || freshStartShown || message != nil || exporterShown || importKind != nil
    }

    /// Takes a file opened from Finder or Files. It replaces a restore
    /// confirmation that hasn't started (the file opened last wins), and
    /// otherwise waits until nothing else is presented.
    private func receiveOpenedFile() {
        guard let url = openedFile else { return }
        openedFile = nil
        OpenedFiles.retain(url)
        if let previous = waitingFile, previous != url {
            OpenedFiles.release(previous)
        }
        waitingFile = url
        if pendingRestore != nil, !restoreStarted, message == nil {
            replaceConfirmation()
        } else {
            presentWaitingFile()
        }
    }

    /// Swaps the confirmation on screen for the waiting file's. A message
    /// can't show over the sheet, so for an unreadable or non-backup file
    /// the sheet closes and the message follows (`isPresenting`).
    private func replaceConfirmation() {
        guard let url = waitingFile else { return }
        switch load(url) {
        case .restore(let restore):
            waitingFile = nil
            releaseShownFile()
            shownFile = url
            pendingRestore = restore
        case .message:
            pendingRestore = nil
        }
    }

    private func presentWaitingFile() {
        guard canPresentOpenedFile, !isPresenting, let url = waitingFile else { return }
        // The opened file comes instead of Choose Another File…'s panel,
        // whichever of the button and the message closing arrived first.
        choosingAnotherFile = false
        waitingFile = nil
        shownFile = url
        openBackup(at: url)
    }

    private func releaseShownFile() {
        guard let url = shownFile else { return }
        shownFile = nil
        OpenedFiles.release(url)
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
            chooseBackupFile()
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
            freshStartShown = true
        }
    }

    /// After Choose Another File…, opens the file panel once the message
    /// has closed. A file opened from outside meanwhile comes first
    /// (`presentWaitingFile`).
    private func chooseAnotherFileIfAsked() {
        guard choosingAnotherFile, !isPresenting else { return }
        choosingAnotherFile = false
        if waitingFile == nil { chooseBackupFile() }
    }

    /// Opens the file panel for a backup: Restore from Backup…, and Choose
    /// Another File… after a file that couldn’t be used. Under UI testing,
    /// takes the newest backup from the test folder instead (the panel
    /// can’t be driven).
    private func chooseBackupFile() {
        if let folder = BackupFiles.uiTestFolder {
            if let url = BackupFiles.newestBackup(in: folder) { openBackup(at: url) }
        } else {
            importKind = .backup
        }
    }

    /// Whether Fresh Start offers to remove HealthTracker's samples from
    /// Apple Health: only on iPhone and iPad with Health connected. When
    /// sync is off, a tombstone would wait and delete samples on some later
    /// reconnect, so Fresh Start keeps Health there.
    private var showsHealthOption: Bool {
        #if os(iOS)
        healthSync?.isConnected == true
        #else
        false
        #endif
    }

    /// Runs Fresh Start (the sheet calls this after confirmation). Saves
    /// pending edits first, so the safety copy has them, and afterwards
    /// clears undo: as with a restore, Edit > Undo can't reverse it; Restore
    /// Previous Data can.
    private func freshStart(removingHealthSamples: Bool) async throws {
        try? modelContext.save()
        try await service().freshStart(removingHealthSamples: removingHealthSamples)
        NotificationCenter.default.post(name: .healthTrackerDataRestored, object: nil)
        #if os(iOS)
        // The service saves in its own context, which the coordinator
        // doesn't watch, so apply the tombstones now rather than at the
        // next launch or background update.
        if removingHealthSamples, let healthSync {
            Task { await healthSync.syncNow() }
        }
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
        switch load(url) {
        case .restore(let restore): pendingRestore = restore
        case .message(let opened): message = opened
        }
    }

    private enum Loaded {
        case restore(PendingRestore)
        case message(BackupMessage)
    }

    /// Reads and decodes a backup file: its restore confirmation, or the
    /// message saying why it can't be restored.
    private func load(_ url: URL) -> Loaded {
        let name = url.lastPathComponent
        let data: Data
        do {
            data = try BackupFiles.read(url)
        } catch {
            return .message(BackupMessage(
                title: String(localized: "Couldn’t Open the File"),
                message: String(localized: "HealthTracker couldn’t read “\(name)”. If it’s in iCloud Drive, make sure it has downloaded, then try again."),
                offersAnotherFile: true
            ))
        }
        do {
            let decoded = try HealthBackupCodec.decode(data)
            return .restore(PendingRestore(file: decoded.backup, name: name))
        } catch HealthBackupError.newerVersion {
            return .message(BackupMessage(
                title: String(localized: "Update HealthTracker First"),
                message: String(localized: "“\(name)” was saved by a newer version of HealthTracker, in a format this version can’t read. Update HealthTracker, then restore it.")
            ))
        } catch HealthBackupError.damaged {
            return .message(BackupMessage(
                title: String(localized: "Backup Is Damaged"),
                message: String(localized: "“\(name)” is a HealthTracker backup, but parts of it are missing or damaged, so it can’t be restored. Try another backup."),
                offersAnotherFile: true
            ))
        } catch HealthBackupError.isSharedRecipe {
            return .message(BackupMessage(
                title: String(localized: "This Is a Recipe"),
                message: String(localized: "“\(name)” is a shared HealthTracker recipe, not a backup. To add it, choose Import Recipe File…")
            ))
        } catch {
            return .message(BackupMessage(
                title: String(localized: "Not a HealthTracker Backup"),
                message: String(localized: "“\(name)” isn’t a HealthTracker backup. Choose a backup saved with Export Backup (a .htbackup file, or .json from an earlier version)."),
                offersAnotherFile: true
            ))
        }
    }

    /// Restores `backup` (the sheet calls this after confirmation). Saves
    /// pending edits first, and afterwards clears undo: a restore can't be
    /// undone with Edit > Undo, only with Restore Previous Data.
    private func restore(_ backup: HealthBackup) async throws -> HealthBackup.Summary {
        // From here an opened file waits for this sheet to close.
        restoreStarted = true
        try? modelContext.save()
        let summary = try await service().restore(backup)
        NotificationCenter.default.post(name: .healthTrackerDataRestored, object: nil)
        return summary
    }

    private func service() async -> BackupService {
        await BackupFiles.service(container: modelContext.container)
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
