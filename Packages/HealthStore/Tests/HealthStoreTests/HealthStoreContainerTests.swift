import Foundation
import SwiftData
import Testing
@testable import HealthStore

@MainActor
struct HealthStoreContainerTests {
    @Test func inMemoryStoreInsertsFetchesAndDeletes() throws {
        let container = try HealthStoreContainer.make(.inMemory)
        let context = ModelContext(container)

        context.insert(ProbeRecord(label: "first"))
        context.insert(ProbeRecord(label: "second"))
        try context.save()

        let records = try context.fetch(FetchDescriptor<ProbeRecord>(sortBy: [SortDescriptor(\.label)]))
        #expect(records.map(\.label) == ["first", "second"])

        context.delete(records[0])
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<ProbeRecord>()) == 1)
    }

    @Test func localStorePersistsAcrossContainers() throws {
        let directory = FileManager.default.temporaryDirectory
            .appending(path: "HealthStoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Test.store")

        do {
            let container = try HealthStoreContainer.make(.local(url: url))
            let context = ModelContext(container)
            context.insert(ProbeRecord(label: "persisted"))
            try context.save()
        }

        let reopened = try HealthStoreContainer.make(.local(url: url))
        let records = try ModelContext(reopened).fetch(FetchDescriptor<ProbeRecord>())
        #expect(records.map(\.label) == ["persisted"])
    }

    @Test func undoAndRedoAnInsert() throws {
        let container = try HealthStoreContainer.make(.inMemory)
        let context = ModelContext(container)
        let undoManager = UndoManager()
        // Tests have no run loop to close event groups, so group by hand.
        undoManager.groupsByEvent = false
        context.undoManager = undoManager

        undoManager.beginUndoGrouping()
        context.insert(ProbeRecord(label: "undoable"))
        undoManager.endUndoGrouping()
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<ProbeRecord>()) == 1)

        undoManager.undo()
        #expect(try context.fetchCount(FetchDescriptor<ProbeRecord>()) == 0)

        undoManager.redo()
        #expect(try context.fetchCount(FetchDescriptor<ProbeRecord>()) == 1)
    }

    @Test func configurationsTargetTheRightCloudKitContainer() {
        let cloudKit = HealthStoreContainer.modelConfiguration(
            for: .cloudKit(containerIdentifier: HealthStoreContainer.cloudKitContainerIdentifier)
        )
        #expect(cloudKit.cloudKitContainerIdentifier == "iCloud.ca.furrypaws.healthtracker")

        // Local and in-memory stores must never mirror to CloudKit.
        #expect(HealthStoreContainer.modelConfiguration(for: .local()).cloudKitContainerIdentifier == nil)
        #expect(HealthStoreContainer.modelConfiguration(for: .inMemory).cloudKitContainerIdentifier == nil)
    }
}
