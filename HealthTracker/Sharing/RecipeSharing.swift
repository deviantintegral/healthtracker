import CoreTransferable
import Foundation
import HealthCore
import HealthStore
import SwiftData
import SwiftUI
import UniformTypeIdentifiers

extension UTType {
    /// A shared recipe: a zip archive with the `.htrecipe` extension,
    /// declared in Info.plist.
    static let healthTrackerRecipe = UTType(exportedAs: "ca.furrypaws.healthtracker.recipe", conformingTo: .zip)
}

/// A recipe for the share sheet. The file is built only when the user picks
/// a destination, from the recipe as it is then, and named after the recipe.
struct SharedRecipeFile: Transferable {
    let recipeID: PersistentIdentifier
    let container: ModelContainer
    let appVersion: String

    /// - Parameter recipe: a saved recipe in `context`.
    @MainActor
    init(_ recipe: Food, in context: ModelContext) {
        recipeID = recipe.persistentModelID
        container = context.container
        appVersion = Bundle.main.marketingVersion
    }

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .healthTrackerRecipe) { file in
            SharedRecipeFile.removeOldSharedFiles()
            // One folder per share, so two recipes with the same name
            // never overwrite each other's file mid-share.
            let folder = SharedRecipeFile.sharedFilesFolder.appending(path: UUID().uuidString, directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let (data, name) = try await file.build()
            let url = folder.appending(path: name)
            try data.write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }

    /// Where shared files are written for the share sheet to send.
    private static var sharedFilesFolder: URL {
        FileManager.default.temporaryDirectory.appending(path: "SharedRecipes", directoryHint: .isDirectory)
    }

    /// Deletes files from shares more than a day old: by then the share
    /// sheet has long finished with them.
    private static func removeOldSharedFiles() {
        let manager = FileManager.default
        let folders = (try? manager.contentsOfDirectory(at: sharedFilesFolder, includingPropertiesForKeys: [.creationDateKey])) ?? []
        let cutoff = Date.now.addingTimeInterval(-24 * 3600)
        for folder in folders {
            let created = (try? folder.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
            if created < cutoff { try? manager.removeItem(at: folder) }
        }
    }

    /// The encoded file and its name.
    @MainActor
    private func build() throws -> (Data, String) {
        guard let recipe = container.mainContext.model(for: recipeID) as? Food else {
            throw CocoaError(.fileNoSuchFile)
        }
        let shared = try RecipeShareExporter.sharedRecipe(for: recipe, appVersion: appVersion)
        return (try SharedRecipeCodec.encode(shared), RecipeShareExporter.fileName(for: recipe))
    }
}

/// Why a recipe can't be shared, for a disabled Share's help text.
extension RecipeShareProblem {
    var reason: String {
        switch self {
        case .notARecipe: String(localized: "Only recipes can be shared.")
        case .staleIngredient(let name): String(localized: "Fix the amounts marked Check amount in \(name) before sharing.")
        case .loop: String(localized: "This recipe contains itself. Remove the ingredient that loops before sharing.")
        }
    }
}

enum RecipeSharing {
    /// Writes the recipe's file into the UI-test folder instead of opening
    /// the share sheet, which XCUITest can't drive.
    @MainActor
    static func writeToUITestFolder(_ recipe: Food, folder: URL) {
        do {
            let shared = try RecipeShareExporter.sharedRecipe(for: recipe, appVersion: Bundle.main.marketingVersion)
            let data = try SharedRecipeCodec.encode(shared)
            let name = (RecipeShareExporter.fileName(for: recipe) as NSString).deletingPathExtension
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = BackupFiles.availableURL(in: folder, name: name, pathExtension: "htrecipe")
            try data.write(to: url, options: .withoutOverwriting)
        } catch {
            assertionFailure("UI-test share failed: \(error)")
        }
    }
}

/// "Share…" for a saved recipe: the share sheet, or under UI testing a
/// button that writes the file to the test folder. Disabled, with the
/// reason as its help, when the recipe needs fixing or `blockedReason` is set.
struct ShareRecipeButton: View {
    @Environment(\.modelContext) private var modelContext
    let recipe: Food
    /// A reason from the caller to disable Share, such as unsaved changes.
    var blockedReason: String?

    var body: some View {
        if let reason = blockedReason ?? RecipeShareExporter.problem(for: recipe)?.reason {
            Button("Share…", systemImage: "square.and.arrow.up") {}
                .disabled(true)
                .help(reason)
                .accessibilityIdentifier("share-recipe")
        } else if let folder = BackupFiles.uiTestFolder {
            Button("Share…", systemImage: "square.and.arrow.up") {
                RecipeSharing.writeToUITestFolder(recipe, folder: folder)
            }
            .accessibilityIdentifier("share-recipe")
        } else {
            ShareLink(item: SharedRecipeFile(recipe, in: modelContext), preview: SharePreview(recipe.name)) {
                Label("Share…", systemImage: "square.and.arrow.up")
            }
            .accessibilityIdentifier("share-recipe")
        }
    }
}

#if os(macOS)
/// The focused window's selected recipe, when it can be shared.
struct ShareableRecipe {
    let name: String
    let file: SharedRecipeFile
    /// Writes the file to the UI-test folder instead of sharing.
    let writeToUITestFolder: (() -> Void)?

    @MainActor
    init(_ recipe: Food, in context: ModelContext) {
        name = recipe.name
        file = SharedRecipeFile(recipe, in: context)
        writeToUITestFolder = BackupFiles.uiTestFolder.map { folder in
            { RecipeSharing.writeToUITestFolder(recipe, folder: folder) }
        }
    }
}

extension FocusedValues {
    /// Set by a window's Foods list when exactly one shareable recipe is selected.
    @Entry var shareableRecipe: ShareableRecipe?
}

/// File > Share Recipe…: the share menu on the Mac, for the focused window's
/// selected recipe. Like other sharing menus it has no keyboard shortcut.
struct ShareRecipeCommands: Commands {
    @FocusedValue(\.shareableRecipe) private var recipe

    var body: some Commands {
        CommandGroup(after: .importExport) {
            if let recipe {
                if let write = recipe.writeToUITestFolder {
                    Button("Share Recipe…", action: write)
                        .accessibilityIdentifier("share-recipe-command")
                } else {
                    ShareLink(item: recipe.file, preview: SharePreview(recipe.name)) {
                        Text("Share Recipe…")
                    }
                    .accessibilityIdentifier("share-recipe-command")
                }
            } else {
                Button("Share Recipe…") {}
                    .disabled(true)
            }
        }
    }
}
#endif
