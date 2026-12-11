import Foundation
import HealthCore
import Observation

/// What an import failure says about retrying. The app's error type adopts it:
/// "no recipe on the page" and "no recipe in the photos" return false, because
/// trying the same input again can't help.
public protocol RecipeImportRetryable: Error {
    /// Whether Try Again is worth offering.
    var offersRetry: Bool { get }
}

/// What an import was asked to read.
public enum RecipeImportRequest<Photo> {
    /// A web page link, as typed.
    case link(String)
    /// Photos of a recipe, in order.
    case photos([Photo])
}

extension RecipeImportRequest: Equatable where Photo: Equatable {}

/// Where the import sheet is.
public enum RecipeImportPhase<Result, Failure> {
    /// The link and photo form.
    case input
    /// An import is running.
    case reading
    /// The last import failed.
    case failed(Failure)
    /// Hand over to the recipe editor: pre-filled from the result, or empty.
    case editing(Result?)
}

extension RecipeImportPhase: Equatable where Result: Equatable, Failure: Equatable {}

/// A photo added to an import, with an identity that survives removals.
public struct RecipeImportPhoto<Photo>: Identifiable {
    public let id: UUID
    public let image: Photo

    public init(id: UUID = UUID(), image: Photo) {
        self.id = id
        self.image = image
    }
}

/// The recipe import sheet's state and rules: the link, the photos, and the
/// phase machine around one import at a time. The view draws it and owns the
/// pickers, camera and words. The view passes in the import work each time
/// one runs, so the model needs nothing from the environment to be built.
///
/// - `Photo`: the app's image type (Core Graphics' image).
/// - `Result`: what an import produces (the app's `RecipeImport`).
/// - `Failure`: why one failed (the app's `RecipeImportError`).
@MainActor @Observable
public final class RecipeImportSheetModel<Photo, Result, Failure: RecipeImportRetryable> {
    public typealias Request = RecipeImportRequest<Photo>

    /// The link field's text.
    public var link = ""
    /// The photos added so far.
    public private(set) var photos: [RecipeImportPhoto<Photo>] = []
    /// Some chosen files or Photos items couldn't be read.
    public private(set) var unreadablePhotos = false
    /// Where the sheet is.
    public private(set) var phase = RecipeImportPhase<Result, Failure>.input
    /// What the last import tried, for Try Again.
    public private(set) var lastRequest: Request?

    @ObservationIgnored private var task: Task<Void, Never>?
    /// Bumped by every run and cancel. A finished import applies only if no
    /// run or cancel came after it started, even if it ignored cancellation.
    @ObservationIgnored private var generation = 0

    /// Does one import. Nothing is saved by it.
    public typealias Importer = @MainActor (Request) async throws(Failure) -> Result

    public init() {}

    // MARK: Link

    /// The link field's status, from HealthCore's rules.
    public var linkStatus: RecipeLink.Parsed { RecipeLink.parse(link) }

    /// Whether Import is enabled.
    public var canImportLink: Bool {
        if case .valid = linkStatus { return true }
        return false
    }

    /// Whether the "enter a web link" footer shows.
    public var showsInvalidLinkFooter: Bool { linkStatus == .invalid }

    /// Dropped or pasted text: fills the link field, trimmed, if it is a web
    /// link. Returns whether it did.
    @discardableResult
    public func receiveText(_ text: String) -> Bool {
        guard case .valid = RecipeLink.parse(text) else { return false }
        link = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return true
    }

    // MARK: Photos

    /// Whether Read Photos is enabled.
    public var canReadPhotos: Bool { !photos.isEmpty }

    /// Adds photos. Pass `chosen` (how many files or items the user picked)
    /// to flag the ones that couldn't be read; leave it out for the camera
    /// and samples, which leaves the flag as it was.
    public func addPhotos(_ images: [Photo], chosen: Int? = nil) {
        if let chosen { unreadablePhotos = images.count < chosen }
        photos += images.map { RecipeImportPhoto(image: $0) }
    }

    /// Removes one photo.
    public func removePhoto(id: UUID) {
        photos.removeAll { $0.id == id }
    }

    // MARK: Importing

    /// Imports the link, if it is a valid web link.
    public func importLink(using importer: @escaping Importer) {
        guard canImportLink else { return }
        run(.link(link), using: importer)
    }

    /// Reads the photos, if there are any.
    public func readPhotos(using importer: @escaping Importer) {
        guard canReadPhotos else { return }
        run(.photos(photos.map(\.image)), using: importer)
    }

    /// Whether Try Again shows: there is a request to repeat and the failure
    /// is one a repeat could fix.
    public var canTryAgain: Bool {
        guard lastRequest != nil, case .failed(let failure) = phase else { return false }
        return failure.offersRetry
    }

    /// Repeats the last request.
    public func tryAgain(using importer: @escaping Importer) {
        guard canTryAgain, let lastRequest else { return }
        run(lastRequest, using: importer)
    }

    /// From a failure, goes on to an empty recipe editor.
    public func startEmptyRecipe() {
        guard case .failed = phase else { return }
        phase = .editing(nil)
    }

    /// Cancels the running import, if any, and drops its result. Reading goes
    /// back to the form; call it too when the sheet closes.
    public func cancel() {
        generation += 1
        task?.cancel()
        task = nil
        if case .reading = phase { phase = .input }
    }

    private func run(_ request: Request, using importer: @escaping Importer) {
        lastRequest = request
        generation += 1
        let mine = generation
        task?.cancel()
        phase = .reading
        task = Task {
            do throws(Failure) {
                let result = try await importer(request)
                guard mine == generation else { return }
                phase = .editing(result)
            } catch {
                guard mine == generation else { return }
                phase = .failed(error)
            }
        }
    }
}
