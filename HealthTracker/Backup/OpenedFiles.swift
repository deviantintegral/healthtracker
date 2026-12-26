import Foundation
import HealthCore
import HealthStore
import SwiftData
import UniformTypeIdentifiers

/// A file opened from outside the app: double-clicked in Finder, or tapped
/// or shared in Files. `RootView.onOpenURL` routes each kind to the window
/// that handles it; other URLs are ignored.
enum OpenedFile: Equatable {
    /// A `.htbackup` file, shown in the window's restore confirmation.
    case backup(URL)
    /// A `.htrecipe` file, shown in the Foods import review.
    case recipe(URL)
    /// A PDF, shown in the Foods restaurant menu import.
    case nutritionPDF(URL)

    /// Chooses by what the file holds, not its name: a zip with
    /// `recipe.json` is a recipe, anything else a backup. A file that can't
    /// be read (yet) goes by its extension, as every `.pdf` does, so the flow
    /// it reaches can say why. Other file types are ignored.
    init?(url: URL) {
        guard url.isFileURL, let type = UTType(filenameExtension: url.pathExtension) else { return nil }
        if type.conforms(to: .pdf) {
            self = .nutritionPDF(url)
            return
        }
        let byName: OpenedFile
        if type.conforms(to: .healthTrackerRecipe) {
            byName = .recipe(url)
        } else if type.conforms(to: .healthTrackerBackup) {
            byName = .backup(url)
        } else {
            return nil
        }
        if let data = try? BackupFiles.read(url) {
            self = SharedRecipeCodec.isRecipeFile(data) ? .recipe(url) : byName
        } else {
            self = byName
        }
    }
}

/// The iOS `Documents/Inbox` copies of opened files, and the UI-test hook
/// that opens a file at launch.
@MainActor
enum OpenedFiles {
    /// Opened files waiting for, or shown in, a confirmation in some window.
    /// The background sweep leaves these alone.
    private static var inUse: Set<URL> = []

    /// Records that a window holds `url` until `release(_:)`.
    static func retain(_ url: URL) {
        inUse.insert(url.standardizedFileURL)
    }

    /// Called when `url`'s confirmation or message has closed, or another
    /// file replaced it. Deletes the iOS Inbox copy; files anywhere else
    /// (on the Mac, or picked in the open panel) are never deleted.
    static func release(_ url: URL) {
        inUse.remove(url.standardizedFileURL)
        #if os(iOS)
        if isInInbox(url) {
            try? FileManager.default.removeItem(at: url)
        }
        #endif
    }

    #if os(iOS)
    /// Where iOS copies a file opened from Files or the share sheet, since
    /// the app doesn't open documents in place.
    private static var inbox: URL {
        URL.documentsDirectory.appending(path: "Inbox", directoryHint: .isDirectory)
    }

    static func isInInbox(_ url: URL) -> Bool {
        let folder = inbox.standardizedFileURL.resolvingSymlinksInPath().path(percentEncoded: false)
        let file = url.standardizedFileURL.resolvingSymlinksInPath().path(percentEncoded: false)
        let prefix = folder.hasSuffix("/") ? folder : folder + "/"
        return file.hasPrefix(prefix)
    }

    /// Deletes Inbox copies no window is holding: ones left by an app that
    /// quit or crashed mid-review. Runs when the app goes to the background
    /// rather than at launch, because at a cold launch the file being opened
    /// is already in the Inbox before `onOpenURL` delivers it.
    static func sweepInbox() {
        let held = Set(inUse.map { $0.resolvingSymlinksInPath().path(percentEncoded: false) })
        let files = (try? FileManager.default.contentsOfDirectory(at: inbox, includingPropertiesForKeys: nil)) ?? []
        for file in files where !held.contains(file.standardizedFileURL.resolvingSymlinksInPath().path(percentEncoded: false)) {
            try? FileManager.default.removeItem(at: file)
        }
    }
    #endif

    // MARK: UI tests

    /// Launch argument that, under `-ui-testing -ui-test-backups YES`, opens
    /// a file at launch through the same handler as `onOpenURL`:
    /// `sample` (a backup of the seeded sample data) or `not-a-backup` (a
    /// text file named `.htbackup`). XCUITest can't double-click in Finder
    /// or tap in Files.
    static let uiTestArgument = "-open-backup"

    /// The same for recipe files: `sample` (the first seeded recipe,
    /// "Tomato lentil soup" with `-seed-recipes`), `backup` (a backup file
    /// named `.htrecipe`, to check content decides) or `not-a-recipe` (a
    /// text file named `.htrecipe`).
    static let uiTestRecipeArgument = "-open-recipe"

    /// The same for a restaurant menu PDF: `sample`, the stub mode's menu.
    static let uiTestMenuArgument = "-open-menu"

    private static var uiTestFileClaimed = false

    /// The file a UI-test launch asks to open, written into the UI-test
    /// folder. Only the first window to ask gets it.
    static func claimUITestFile(container: ModelContainer) async -> URL? {
        guard !uiTestFileClaimed, let folder = BackupFiles.uiTestFolder else { return nil }
        let defaults = UserDefaults.standard
        if defaults.string(forKey: String(uiTestMenuArgument.dropFirst())) == "sample" {
            uiTestFileClaimed = true
            let url = folder.appending(path: "Juniper Lane Menu.pdf")
            return (try? RestaurantImportSamples.menuPDF().write(to: url)) == nil ? nil : url
        }
        if let kind = defaults.string(forKey: String(uiTestRecipeArgument.dropFirst())) {
            uiTestFileClaimed = true
            return recipeFile(kind, container: container, folder: folder)
        }
        guard let kind = defaults.string(forKey: String(uiTestArgument.dropFirst())) else { return nil }
        uiTestFileClaimed = true
        do {
            switch kind {
            case "sample":
                // The sample data was seeded synchronously at launch.
                let backup = try await BackupFiles.service(container: container).export()
                let name = try BackupFiles.writeBackup(HealthBackupCodec.encode(backup), to: folder)
                return folder.appending(path: name)
            case "not-a-backup":
                let url = folder.appending(path: "Shopping List.htbackup")
                try Data("Eggs, milk, bread.\n".utf8).write(to: url)
                return url
            default:
                return nil
            }
        } catch {
            return nil
        }
    }

    /// The Darwin notification a running UI test posts, after `-open-menu`,
    /// to open another PDF: XCUITest's own `open(_:)` relaunches the app.
    /// The file holds a web page's text, not a PDF.
    static let uiTestMenuNotification = "ca.furrypaws.healthtracker.uitest.open-menu"

    private static var laterUITestFiles: AsyncStream<Void>.Continuation?

    /// The files a UI test opens while the app runs, for the window that
    /// claimed the launch's file.
    static func uiTestFilesOpenedLater() -> AsyncStream<URL> {
        guard let folder = BackupFiles.uiTestFolder else { return AsyncStream { $0.finish() } }
        let (requests, continuation) = AsyncStream.makeStream(of: Void.self)
        laterUITestFiles = continuation
        // The callback is a C function: it captures nothing.
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(), nil,
            { _, _, _, _, _ in Task { @MainActor in OpenedFiles.laterUITestFiles?.yield() } },
            uiTestMenuNotification as CFString, nil, .deliverImmediately)
        return AsyncStream {
            for await _ in requests {
                let url = folder.appending(path: "Juniper Lane Drinks.pdf")
                if (try? Data("<html>Not found</html>".utf8).write(to: url)) != nil { return url }
            }
            return nil
        }
    }

    private static func recipeFile(_ kind: String, container: ModelContainer, folder: URL) -> URL? {
        do {
            switch kind {
            case "sample":
                let recipes = try container.mainContext.fetch(FetchDescriptor<Food>(predicate: #Predicate { $0.recipeServings != nil }, sortBy: [SortDescriptor(\.name)]))
                guard let recipe = recipes.first(where: { $0.name == "Tomato lentil soup" }) ?? recipes.first else { return nil }
                RecipeSharing.writeToUITestFolder(recipe, folder: folder)
                return BackupFiles.newestFile(in: folder, pathExtension: "htrecipe")
            case "backup":
                let data = try HealthBackupCodec.encode(HealthBackup())
                let url = folder.appending(path: "Backup Named Recipe.htrecipe")
                try data.write(to: url)
                return url
            case "not-a-recipe":
                let url = folder.appending(path: "Shopping List.htrecipe")
                try Data("Eggs, milk, bread.\n".utf8).write(to: url)
                return url
            default:
                return nil
            }
        } catch {
            return nil
        }
    }
}
