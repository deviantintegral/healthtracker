import Foundation
import os
import SwiftData

private let logger = Logger(subsystem: "ca.furrypaws.healthtracker", category: "Undo")

// Undo for SwiftData edits, recorded by the app instead of SwiftData.
//
// SwiftData's own undo (a `ModelContext.undoManager`) restores values in
// memory but doesn't save them: after undoing an edit made before the last
// save, the context reports no changes, so the store keeps the edited value.
// Undoing a deletion re-inserts the model in memory, but saving doesn't bring
// it back in the store. Every edit here is saved straight away (autosave or
// an explicit save), so SwiftData's undo would lose every undo after a
// relaunch and never reach iCloud or Apple Health.
//
// Instead, `ModelContext.edit(undoManager:_:)` saves, runs the edit, and
// records what it inserted, changed and deleted, with the changed and deleted
// models' values read from the store before the edit. Undo reverses those with
// ordinary model changes (which SwiftData does save) through the same
// recorder, so redo comes for free. Never also set `ModelContext.undoManager`:
// SwiftData would register its own, unsaved, undo for the same edit.

/// A model the app can undo edits to. Every stored attribute and to-one
/// relationship must be in `UndoValues`: `undoPropertyNames` lists them, and
/// a test checks that list against the schema, so a new field can't be
/// silently left out of undo.
@MainActor
public protocol UndoableModel: PersistentModel {
    associatedtype UndoValues

    /// Every stored attribute, and to-one relationships as identifiers.
    var undoValues: UndoValues { get }

    /// Sets every value in `values`, finding related models through
    /// `resolver` (they may have been deleted and re-created since).
    func applyUndoValues(_ values: UndoValues, resolver: ModelUndoResolver)

    /// A blank model to insert when undoing a deletion; `applyUndoValues`
    /// then fills it in.
    static func makeForUndo() -> Self

    /// The schema's names for the stored properties `UndoValues` covers,
    /// including relationships it restores.
    static var undoPropertyNames: Set<String> { get }

    /// Models a cascade delete rule deletes along with this one.
    var undoCascade: [any UndoableModel] { get }

    /// Deletes the model when undoing its insertion.
    func deleteForUndo(in context: ModelContext)
}

extension UndoableModel {
    public var undoCascade: [any UndoableModel] { [] }

    public func deleteForUndo(in context: ModelContext) {
        context.delete(self)
    }
}

/// Finds the live model for an identifier recorded earlier. A model that
/// undo deleted and re-created has a new identifier; the recorder maps the
/// old one to its replacement.
@MainActor
public struct ModelUndoResolver {
    let context: ModelContext
    let recorder: ModelUndoRecorder

    public func model<M: PersistentModel>(_ id: PersistentIdentifier?, as type: M.Type = M.self) -> M? {
        guard let id else { return nil }
        if let replacement = recorder.replacement(for: id) {
            return replacement as? M
        }
        return live(id, as: type, in: context)
    }

    public func models<M: PersistentModel>(_ ids: [PersistentIdentifier], as type: M.Type = M.self) -> [M] {
        ids.compactMap { model($0, as: type) }
    }
}

/// A live, undeleted model with this identifier in `context`, if any. It
/// always fetches: another context (the Health sync engine's) may have
/// deleted the model from the store while this context still has it
/// registered.
@MainActor
func live<M: PersistentModel>(_ id: PersistentIdentifier, as type: M.Type, in context: ModelContext) -> M? {
    let descriptor = FetchDescriptor<M>(predicate: #Predicate { $0.persistentModelID == id })
    return (try? context.fetch(descriptor))?.first
}

extension ModelContext {
    /// The live model for an identifier recorded earlier (a copy on the
    /// Log's clipboard), or `nil` once it's gone. Undoing a deletion
    /// re-creates the model with a new identifier; this follows it there.
    @MainActor
    public func liveModel<M: PersistentModel>(_ id: PersistentIdentifier, as type: M.Type = M.self) -> M? {
        if let replacement = ModelUndoRecorder.shared.replacement(for: id) {
            return live(replacement.persistentModelID, as: type, in: self)
        }
        return live(id, as: type, in: self)
    }

    /// The live model for one an editor was opened on, or `nil` if it was
    /// deleted meanwhile, in this context or another. An editor's Save
    /// checks this before it reads or writes the model, and writes to the
    /// result: it's another object once undo re-created the model. The
    /// model's own `isDeleted` and `modelContext` don't show a deletion
    /// made through another context.
    @MainActor
    public func liveModel<M: PersistentModel>(of model: M) -> M? {
        liveModel(model.persistentModelID, as: M.self)
    }
}

/// Records app edits on an undo manager and reverses them on undo.
@MainActor
public final class ModelUndoRecorder {
    /// One recorder for the app. It only keeps the map from deleted models
    /// to their re-created replacements, which identifiers are unique
    /// across containers.
    public static let shared = ModelUndoRecorder()

    private var replacements: [PersistentIdentifier: any PersistentModel] = [:]

    /// The live model that replaced a deleted one, following chains of
    /// deletion and re-creation.
    func replacement(for id: PersistentIdentifier) -> (any PersistentModel)? {
        var id = id
        var found: (any PersistentModel)?
        while let next = replacements[id] {
            found = next
            if !next.isDeleted { return next }
            let nextID = next.persistentModelID
            guard nextID != id else { break }
            id = nextID
        }
        return found.flatMap { $0.isDeleted ? nil : $0 }
    }

    /// Saves `context`, runs `body`, saves again and registers the undo of
    /// what `body` changed. Changes `body` makes to models that aren't
    /// `UndoableModel`s are saved but not undoable. If a save fails, the
    /// edit stays in memory for autosave to retry, and isn't undoable.
    func perform<Result>(
        in context: ModelContext,
        undoManager: UndoManager,
        _ body: () throws -> Result
    ) rethrows -> Result {
        // Bring the store up to date, so it holds the values from before
        // `body` for the snapshot below.
        let storeIsCurrent = save(context)
        let result = try body()
        guard storeIsCurrent else {
            _ = save(context)
            return result
        }
        let edit = UndoRecord(capturing: context)
        guard save(context), !edit.isEmpty else { return result }
        let box = UndoBox(context: context, undoManager: undoManager, record: edit.withPermanentIdentifiers(droppingSurvivorsIn: context))
        undoManager.registerUndo(withTarget: self) { recorder in
            MainActor.assumeIsolated {
                recorder.reverse(box)
            }
        }
        return result
    }

    private func reverse(_ box: UndoBox) {
        let context = box.context
        perform(in: context, undoManager: box.undoManager) {
            box.record.reverse(in: context, recorder: self)
        }
    }

    private func save(_ context: ModelContext) -> Bool {
        do {
            try context.save()
            return true
        } catch {
            logger.error("Couldn’t save an edit: \(error, privacy: .public)")
            return false
        }
    }

    fileprivate func setReplacement(_ model: any PersistentModel, for id: PersistentIdentifier) {
        replacements[id] = model
    }
}

/// Carries non-Sendable state into the undo manager's handler, which always
/// runs on the main actor.
private struct UndoBox: @unchecked Sendable {
    let context: ModelContext
    let undoManager: UndoManager
    let record: UndoRecord
}

/// What one edit inserted, changed and deleted, and how to reverse it.
@MainActor
private struct UndoRecord {
    /// Models the edit inserted. Their identifiers are only permanent after
    /// the save, so they are read in `withPermanentIdentifiers()`.
    var insertedModels: [any UndoableModel] = []
    var inserted: [InsertedModel] = []
    var changed: [ChangedModel] = []
    var deleted: [DeletedModel] = []

    var isEmpty: Bool { insertedModels.isEmpty && inserted.isEmpty && changed.isEmpty && deleted.isEmpty }

    init(capturing context: ModelContext) {
        let store = ModelContext(context.container)
        store.autosaveEnabled = false
        insertedModels = context.insertedModelsArray.compactMap { $0 as? any UndoableModel }
        for model in context.changedModelsArray {
            guard let model = model as? any UndoableModel else { continue }
            if let change = ChangedModel(model, store: store) {
                changed.append(change)
            }
        }
        var seen = Set<PersistentIdentifier>()
        for model in context.deletedModelsArray {
            guard let model = model as? any UndoableModel else { continue }
            DeletedModel.capture(model, store: store, into: &deleted, seen: &seen)
        }
    }

    /// The record once the edit is saved. A model captured as deleted
    /// through its parent's cascade rule but still in the store after the
    /// save wasn't deleted: the edit moved it to another parent first (an
    /// entry pasted into another meal, whose emptied meal was deleted). It
    /// is left to its change record, so undo moves it back rather than
    /// re-creating a copy.
    func withPermanentIdentifiers(droppingSurvivorsIn context: ModelContext) -> UndoRecord {
        var record = self
        record.inserted = insertedModels.map(InsertedModel.init)
        record.insertedModels = []
        record.deleted = deleted.filter { !$0.isLive(context) }
        return record
    }

    /// Re-creates what was deleted, restores what changed and deletes what
    /// was inserted.
    func reverse(in context: ModelContext, recorder: ModelUndoRecorder) {
        let resolver = ModelUndoResolver(context: context, recorder: recorder)
        // Re-create every deleted model before filling any in, so their
        // relationships to each other resolve.
        let created = deleted.map { ($0, $0.recreate(context)) }
        for (deleted, model) in created {
            recorder.setReplacement(model, for: deleted.id)
        }
        for (deleted, model) in created {
            deleted.apply(model, resolver)
        }
        for change in changed {
            change.restore(resolver)
        }
        for insert in inserted {
            insert.delete(context, resolver)
        }
    }
}

@MainActor
private struct InsertedModel {
    let delete: (ModelContext, ModelUndoResolver) -> Void

    init(_ model: any UndoableModel) {
        delete = Self.deleter(for: model)
    }

    private static func deleter<M: UndoableModel>(for model: M) -> (ModelContext, ModelUndoResolver) -> Void {
        let id = model.persistentModelID
        return { context, resolver in
            resolver.model(id, as: M.self)?.deleteForUndo(in: context)
        }
    }
}

@MainActor
private struct ChangedModel {
    let restore: (ModelUndoResolver) -> Void

    init?(_ model: any UndoableModel, store: ModelContext) {
        guard let restore = Self.restorer(for: model, store: store) else { return nil }
        self.restore = restore
    }

    private static func restorer<M: UndoableModel>(for model: M, store: ModelContext) -> ((ModelUndoResolver) -> Void)? {
        let id = model.persistentModelID
        guard let before = live(id, as: M.self, in: store)?.undoValues else { return nil }
        return { resolver in
            resolver.model(id, as: M.self)?.applyUndoValues(before, resolver: resolver)
        }
    }
}

@MainActor
private struct DeletedModel {
    let id: PersistentIdentifier
    let recreate: (ModelContext) -> any PersistentModel
    let apply: (any PersistentModel, ModelUndoResolver) -> Void
    /// Whether the model is still in `context`, so wasn't deleted.
    let isLive: (ModelContext) -> Bool

    /// Records `model`'s stored values, and those of the models its cascade
    /// rules delete with it.
    static func capture(
        _ model: any UndoableModel,
        store: ModelContext,
        into deleted: inout [DeletedModel],
        seen: inout Set<PersistentIdentifier>
    ) {
        guard seen.insert(model.persistentModelID).inserted,
              let snapshot = snapshot(model, store: store)
        else { return }
        deleted.append(snapshot.record)
        for child in snapshot.cascade {
            capture(child, store: store, into: &deleted, seen: &seen)
        }
    }

    private static func snapshot<M: UndoableModel>(_ model: M, store: ModelContext) -> (record: DeletedModel, cascade: [any UndoableModel])? {
        let id = model.persistentModelID
        guard let stored = live(id, as: M.self, in: store) else { return nil }
        let values = stored.undoValues
        let record = DeletedModel(
            id: id,
            recreate: { context in
                let model = M.makeForUndo()
                context.insert(model)
                return model
            },
            apply: { model, resolver in
                (model as? M)?.applyUndoValues(values, resolver: resolver)
            },
            isLive: { context in
                live(id, as: M.self, in: context) != nil
            }
        )
        return (record, stored.undoCascade)
    }
}

extension ModelContext {
    /// Runs an edit, saves it, and records its undo on `undoManager` (the
    /// editing window's). Without an undo manager the edit is saved but
    /// can't be undone.
    @MainActor
    public func edit<Result>(undoManager: UndoManager?, _ body: () throws -> Result) rethrows -> Result {
        guard let undoManager else {
            let result = try body()
            try? save()
            return result
        }
        return try ModelUndoRecorder.shared.perform(in: self, undoManager: undoManager, body)
    }
}
