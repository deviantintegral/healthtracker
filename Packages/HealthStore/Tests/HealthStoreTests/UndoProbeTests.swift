import Foundation
import HealthCore
import SwiftData
import Testing
@testable import HealthStore

/// Throwaway probe: prints how SwiftData's undo interacts with saving.
@MainActor
struct UndoProbeTests {
    enum Store: String, CaseIterable { case memory, disk }
    enum Ctx: String, CaseIterable { case plain, main }

    private func setUp(_ store: Store, _ ctx: Ctx) throws -> (ModelContainer, ModelContext, UndoManager) {
        let config: StoreConfiguration
        switch store {
        case .memory: config = .inMemory
        case .disk:
            let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            config = .local(url: dir.appending(path: "Probe.store"))
        }
        let container = try HealthStoreContainer.make(config)
        let context = ctx == .main ? container.mainContext : ModelContext(container)
        context.autosaveEnabled = false
        let undo = UndoManager()
        undo.groupsByEvent = false
        context.undoManager = undo
        return (container, context, undo)
    }

    private func group(_ undo: UndoManager, _ body: () -> Void) {
        undo.beginUndoGrouping(); body(); undo.endUndoGrouping()
    }

    private func stored(_ container: ModelContainer) throws -> [Double] {
        try ModelContext(container).fetch(FetchDescriptor<WeightEntry>()).map(\.kilograms).sorted()
    }

    private func log(_ s: String) { print("UNDOPROBE \(s)") }

    @Test(arguments: Store.allCases, Ctx.allCases)
    func probe(store: Store, ctx: Ctx) throws {
        let tag = "\(store.rawValue)/\(ctx.rawValue)"

        // A: edit, save, undo, save.
        do {
            let (c, context, undo) = try setUp(store, ctx)
            let w = WeightEntry(kilograms: 80)
            group(undo) { context.insert(w) }
            try context.save()
            group(undo) { w.kilograms = 81 }
            try context.save()
            undo.undo()
            context.processPendingChanges()
            log("\(tag) A editUndo: value=\(w.kilograms) ctx.hasChanges=\(context.hasChanges) model.hasChanges=\(w.hasChanges) changed=\(context.changedModelsArray.count)")
            try context.save()
            log("\(tag) A editUndo stored=\(try stored(c))")
            // Redo.
            undo.redo()
            log("\(tag) A redo: value=\(w.kilograms) ctx.hasChanges=\(context.hasChanges)")
            try context.save()
            log("\(tag) A redo stored=\(try stored(c))")
        }

        // B: edit without a save in between, undo, save.
        do {
            let (c, context, undo) = try setUp(store, ctx)
            let w = WeightEntry(kilograms: 80)
            group(undo) { context.insert(w) }
            try context.save()
            group(undo) { w.kilograms = 81 }
            undo.undo()
            log("\(tag) B unsavedEditUndo: value=\(w.kilograms) ctx.hasChanges=\(context.hasChanges)")
            try context.save()
            log("\(tag) B stored=\(try stored(c))")
        }

        // C: insert, save, undo, save.
        do {
            let (c, context, undo) = try setUp(store, ctx)
            group(undo) { context.insert(WeightEntry(kilograms: 70)) }
            try context.save()
            undo.undo()
            log("\(tag) C insertUndo: ctx.hasChanges=\(context.hasChanges) deleted=\(context.deletedModelsArray.count)")
            try context.save()
            log("\(tag) C stored=\(try stored(c))")
        }

        // D: delete, save, undo, save.
        do {
            let (c, context, undo) = try setUp(store, ctx)
            let w = WeightEntry(kilograms: 60)
            group(undo) { context.insert(w) }
            try context.save()
            group(undo) { context.delete(w) }
            try context.save()
            undo.undo()
            log("\(tag) D deleteUndo: ctx.hasChanges=\(context.hasChanges) inserted=\(context.insertedModelsArray.count)")
            try context.save()
            log("\(tag) D stored=\(try stored(c))")
        }

        // E: workaround, reassign the same value after undo.
        do {
            let (c, context, undo) = try setUp(store, ctx)
            let w = WeightEntry(kilograms: 80)
            group(undo) { context.insert(w) }
            try context.save()
            group(undo) { w.kilograms = 81 }
            try context.save()
            undo.undo()
            undo.disableUndoRegistration()
            w.kilograms = w.kilograms
            undo.enableUndoRegistration()
            log("\(tag) E sameValue: ctx.hasChanges=\(context.hasChanges)")
            try context.save()
            log("\(tag) E stored=\(try stored(c))")
        }

        // F: workaround, set a different value then back.
        do {
            let (c, context, undo) = try setUp(store, ctx)
            let w = WeightEntry(kilograms: 80)
            group(undo) { context.insert(w) }
            try context.save()
            group(undo) { w.kilograms = 81 }
            try context.save()
            undo.undo()
            let v = w.kilograms
            undo.disableUndoRegistration()
            w.kilograms = v + 1
            w.kilograms = v
            undo.enableUndoRegistration()
            log("\(tag) F bounce: value=\(w.kilograms) ctx.hasChanges=\(context.hasChanges)")
            try context.save()
            log("\(tag) F stored=\(try stored(c))")
        }

        // G: a fresh fetch in the same context after undo.
        do {
            let (_, context, undo) = try setUp(store, ctx)
            let w = WeightEntry(kilograms: 80)
            group(undo) { context.insert(w) }
            try context.save()
            group(undo) { w.kilograms = 81 }
            try context.save()
            undo.undo()
            let fetched = try context.fetch(FetchDescriptor<WeightEntry>()).map(\.kilograms)
            log("\(tag) G sameContextFetch=\(fetched) identical=\(try context.fetch(FetchDescriptor<WeightEntry>()).first === w)")
        }

        // H: undo of a two-step edit (edit, save, edit, save, undo).
        do {
            let (c, context, undo) = try setUp(store, ctx)
            let w = WeightEntry(kilograms: 80)
            group(undo) { context.insert(w) }
            try context.save()
            group(undo) { w.kilograms = 81 }
            try context.save()
            group(undo) { w.kilograms = 82 }
            try context.save()
            undo.undo()
            log("\(tag) H secondUndo: value=\(w.kilograms) ctx.hasChanges=\(context.hasChanges)")
            try context.save()
            log("\(tag) H stored=\(try stored(c))")
        }
    }
}
