import Foundation
import Testing
import HealthCore

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

private func uuid(_ n: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", n))!
}

private func sample(_ n: Int, syncIdentifier: String? = nil, kilograms: Double = 80) -> HealthSampleSnapshot {
    HealthSampleSnapshot(
        sampleUUID: uuid(n), syncIdentifier: syncIdentifier, syncVersion: syncIdentifier == nil ? nil : 1,
        date: t0, value: kilograms, sourceName: "Scale"
    )
}

private func appWeight(_ n: Int, version: Int = 1, lastWritten: Int? = nil) -> AppWeightSnapshot {
    AppWeightSnapshot(id: uuid(n), origin: .app, version: version, lastWrittenVersion: lastWritten, date: t0, kilograms: 80)
}

private func healthWeight(_ n: Int, sample: Int) -> AppWeightSnapshot {
    AppWeightSnapshot(
        id: uuid(n), origin: .health(sampleUUID: uuid(sample), sourceName: "Scale"),
        version: 1, lastWrittenVersion: nil, date: t0, kilograms: 80
    )
}

struct HealthSyncIdentifierTests {
    @Test func identifiersRoundTripAndRecogniseOwnSamples() {
        let id = uuid(7)
        let identifier = HealthSyncIdentifier.make(kind: .weight, id: id)
        #expect(identifier == "ca.furrypaws.healthtracker.weight.00000000-0000-0000-0000-000000000007")
        #expect(HealthSyncIdentifier.parse(identifier)?.kind == .weight)
        #expect(HealthSyncIdentifier.parse(identifier)?.id == id)
        #expect(HealthSyncIdentifier.parse(HealthSyncIdentifier.make(kind: .food, id: id))?.kind == .food)

        for foreign in ["", "com.example.app.weight.\(id.uuidString)", "ca.furrypaws.healthtracker.steps.\(id.uuidString)",
                        "ca.furrypaws.healthtracker.weight.not-a-uuid", "ca.furrypaws.healthtracker.weight."] {
            #expect(HealthSyncIdentifier.parse(foreign) == nil, "\(foreign)")
        }
        #expect(sample(1, syncIdentifier: identifier).isOwnSample)
        #expect(!sample(1, syncIdentifier: "com.example.app.1").isOwnSample)
        #expect(!sample(1).isOwnSample)
    }
}

struct WeightIncomingReconciliationTests {
    struct Case: Sendable, CustomTestStringConvertible {
        let name: String
        let added: [HealthSampleSnapshot]
        let deleted: [UUID]
        let appEntries: [AppWeightSnapshot]
        let expected: [WeightAction]
        var testDescription: String { name }
    }

    static let cases: [Case] = [
        Case(
            name: "foreign samples upsert by sample UUID; own samples are skipped",
            added: [sample(1), sample(2, syncIdentifier: HealthSyncIdentifier.make(kind: .weight, id: uuid(50))), sample(3)],
            deleted: [], appEntries: [appWeight(50)],
            expected: [.upsertFromHealth(sample(1)), .upsertFromHealth(sample(3))]
        ),
        Case(
            name: "an already-imported sample upserts again (updates in place)",
            added: [sample(1, kilograms: 81)], deleted: [], appEntries: [healthWeight(10, sample: 1)],
            expected: [.upsertFromHealth(sample(1, kilograms: 81))]
        ),
        Case(
            name: "deleting an imported sample deletes its entry; unknown and own deletions are ignored",
            added: [], deleted: [uuid(1), uuid(2), uuid(50)],
            appEntries: [healthWeight(10, sample: 1), appWeight(50)],
            expected: [.deleteImported(sampleUUID: uuid(1))]
        ),
        Case(
            name: "a sample added and deleted in one batch only deletes",
            added: [sample(1)], deleted: [uuid(1)], appEntries: [healthWeight(10, sample: 1)],
            expected: [.deleteImported(sampleUUID: uuid(1))]
        ),
        Case(
            name: "duplicates for one sample merge into the lowest id",
            added: [], deleted: [],
            appEntries: [healthWeight(30, sample: 1), healthWeight(10, sample: 1), healthWeight(20, sample: 1), healthWeight(40, sample: 2)],
            expected: [.mergeDuplicates(keep: uuid(10), remove: [uuid(20), uuid(30)])]
        ),
        Case(
            name: "duplicates of a deleted sample are deleted, not merged",
            added: [], deleted: [uuid(1)],
            appEntries: [healthWeight(10, sample: 1), healthWeight(20, sample: 1)],
            expected: [.deleteImported(sampleUUID: uuid(1))]
        ),
    ]

    @Test(arguments: cases)
    func incoming(_ c: Case) {
        let actions = WeightReconciler.reconcileIncoming(added: c.added, deletedSampleUUIDs: c.deleted, appEntries: c.appEntries)
        #expect(actions == c.expected)
    }

    private static func ownDeletion(of entry: Int, sample: Int = 99, version: Int?) -> HealthDeletedSample {
        HealthDeletedSample(
            sampleUUID: uuid(sample),
            syncIdentifier: HealthSyncIdentifier.make(kind: .weight, id: uuid(entry)),
            syncVersion: version
        )
    }

    @Test func deletingTheAppsOwnSampleAtItsWrittenVersionDeletesTheEntry() {
        let entries = [appWeight(50, version: 2, lastWritten: 2)]
        #expect(WeightReconciler.reconcileIncoming(
            added: [], deleted: [Self.ownDeletion(of: 50, version: 2)], appEntries: entries
        ) == [.deleteAppEntry(id: uuid(50))])
        // A higher version (written by another device) also counts, once.
        #expect(WeightReconciler.reconcileIncoming(
            added: [], deleted: [Self.ownDeletion(of: 50, sample: 98, version: 3), Self.ownDeletion(of: 50, version: 2)],
            appEntries: entries
        ) == [.deleteAppEntry(id: uuid(50))])
    }

    @Test func olderVersionsAndUnwrittenOrUnknownEntriesIgnoreOwnDeletions() {
        // HealthKit replacing version 1 after the entry was rewritten at 2.
        #expect(WeightReconciler.reconcileIncoming(
            added: [], deleted: [Self.ownDeletion(of: 50, version: 1)],
            appEntries: [appWeight(50, version: 2, lastWritten: 2)]
        ).isEmpty)
        // Never written on this device: the next pass writes it.
        #expect(WeightReconciler.reconcileIncoming(
            added: [], deleted: [Self.ownDeletion(of: 50, version: 1)],
            appEntries: [appWeight(50, version: 1, lastWritten: nil)]
        ).isEmpty)
        // No version to compare, an unknown entry, or another kind's identifier.
        let food = HealthDeletedSample(
            sampleUUID: uuid(97), syncIdentifier: HealthSyncIdentifier.make(kind: .food, id: uuid(50)), syncVersion: 5
        )
        #expect(WeightReconciler.reconcileIncoming(
            added: [], deleted: [Self.ownDeletion(of: 50, version: nil), Self.ownDeletion(of: 51, version: 9), food],
            appEntries: [appWeight(50, version: 1, lastWritten: 1)]
        ).isEmpty)
    }
}

struct WeightOutgoingReconciliationTests {
    struct Case: Sendable, CustomTestStringConvertible {
        let name: String
        let appEntries: [AppWeightSnapshot]
        let tombstones: [HealthTombstone]
        let expected: [WeightAction]
        var testDescription: String { name }
    }

    static let cases: [Case] = [
        Case(
            name: "never-written and newer versions write; equal versions do nothing",
            appEntries: [appWeight(1), appWeight(2, version: 3, lastWritten: 2), appWeight(3, version: 2, lastWritten: 2)],
            tombstones: [],
            expected: [.writeToHealth(appWeight(1)), .writeToHealth(appWeight(2, version: 3, lastWritten: 2))]
        ),
        Case(
            name: "a version behind the written one (an undone edit) rewrites above the written version",
            appEntries: [appWeight(1, version: 1, lastWritten: 2), appWeight(2, version: 2, lastWritten: 5)],
            tombstones: [],
            expected: [
                .writeToHealth(appWeight(1, version: 3, lastWritten: 2)),
                .writeToHealth(appWeight(2, version: 6, lastWritten: 5)),
            ]
        ),
        Case(
            name: "weight tombstones delete by sync identifier; food tombstones are left for the food rules",
            appEntries: [],
            tombstones: [
                HealthTombstone(syncIdentifier: HealthSyncIdentifier.make(kind: .weight, id: uuid(5)), kind: .weight),
                HealthTombstone(syncIdentifier: HealthSyncIdentifier.make(kind: .food, id: uuid(6)), kind: .food),
            ],
            expected: [.deleteFromHealth(syncIdentifier: HealthSyncIdentifier.make(kind: .weight, id: uuid(5)))]
        ),
        Case(
            name: "Health-origin entries never produce an action",
            appEntries: [healthWeight(10, sample: 1)], tombstones: [], expected: []
        ),
    ]

    @Test(arguments: cases)
    func outgoing(_ c: Case) {
        #expect(WeightReconciler.reconcileOutgoing(appEntries: c.appEntries, tombstones: c.tombstones) == c.expected)
    }

    @Test func writesCarryTheEntrysSyncMetadata() {
        let entry = appWeight(2, version: 3, lastWritten: 2)
        #expect(entry.syncMetadata == HealthSyncMetadata(
            identifier: "ca.furrypaws.healthtracker.weight.00000000-0000-0000-0000-000000000002", version: 3
        ))
        #expect(healthWeight(10, sample: 1).syncMetadata == nil)
    }
}

/// After HealthKit rejected the stored anchor: Health-origin weights this
/// device imported whose samples are gone are pruned, with a guard for
/// unreadable weights.
struct WeightFullImportReconciliationTests {
    @Test func fullImportPrunesImportedWeightsGoneFromHealth() {
        let own = sample(5, syncIdentifier: HealthSyncIdentifier.make(kind: .weight, id: uuid(20)))
        let actions = WeightReconciler.reconcileFullImport(
            current: [sample(1), sample(2, kilograms: 79), own],
            appEntries: [
                // Sample 1 was imported twice (two devices at once): merged, not pruned.
                healthWeight(11, sample: 1), healthWeight(10, sample: 1),
                healthWeight(12, sample: 2),
                // Samples 3 and 4 were deleted in Health while the anchor was unusable.
                healthWeight(14, sample: 4), healthWeight(13, sample: 3),
                // App-origin weights are never pruned, written or not.
                appWeight(20, lastWritten: 1), appWeight(21),
            ],
            importedHere: [uuid(1), uuid(2), uuid(3), uuid(4)]
        )
        #expect(actions == [
            .mergeDuplicates(keep: uuid(10), remove: [uuid(11)]),
            .upsertFromHealth(sample(1)),
            .upsertFromHealth(sample(2, kilograms: 79)),
            .deleteImported(sampleUUID: uuid(3)),
            .deleteImported(sampleUUID: uuid(4)),
        ])
    }

    @Test func fullImportPrunesNothingWithoutOtherSourcesSamples() {
        // Weight reading is off: Health returns only the app's own samples
        // (or none), which can't be told apart from every weight deleted.
        let own = sample(5, syncIdentifier: HealthSyncIdentifier.make(kind: .weight, id: uuid(20)))
        let entries = [healthWeight(10, sample: 1), healthWeight(11, sample: 2), appWeight(20, lastWritten: 1)]
        let importedHere: Set<UUID> = [uuid(1), uuid(2)]
        #expect(WeightReconciler.reconcileFullImport(current: [own], appEntries: entries, importedHere: importedHere).isEmpty)
        #expect(WeightReconciler.reconcileFullImport(current: [], appEntries: entries, importedHere: importedHere).isEmpty)
    }

    @Test func fullImportKeepsWeightsThisDeviceDidNotImport() {
        // Sample 3 was imported on another device and synced here through
        // iCloud; this device's Health never had it. Sample 4 was imported
        // before this device kept a record. Neither is pruned; sample 2,
        // imported here and gone from Health, is.
        let actions = WeightReconciler.reconcileFullImport(
            current: [sample(1)],
            appEntries: [healthWeight(10, sample: 1), healthWeight(12, sample: 2), healthWeight(13, sample: 3), healthWeight(14, sample: 4)],
            importedHere: [uuid(1), uuid(2), uuid(9)]
        )
        #expect(actions == [.upsertFromHealth(sample(1)), .deleteImported(sampleUUID: uuid(2))])
    }

    @Test func importedSamplesFollowUpsertsAndDeletedImports() {
        let actions: [WeightAction] = [
            .mergeDuplicates(keep: uuid(10), remove: [uuid(11)]),
            .upsertFromHealth(sample(1)),
            .upsertFromHealth(sample(2)),
            .deleteImported(sampleUUID: uuid(3)),
            .deleteImported(sampleUUID: uuid(8)),
            .deleteAppEntry(id: uuid(20)),
        ]
        // Sample 4's entry was already deleted through iCloud, so only the
        // deleted list removes it.
        #expect(WeightReconciler.importedSamples([uuid(1), uuid(3), uuid(4)], after: actions, deleted: [uuid(3), uuid(4)])
            == [uuid(1), uuid(2)])
        #expect(WeightReconciler.importedSamples([uuid(5)], after: [], deleted: []) == [uuid(5)])
    }

    @Test func aFullImportRecordsExactlyTheOtherSourcesSamples() {
        let own = sample(5, syncIdentifier: HealthSyncIdentifier.make(kind: .weight, id: uuid(20)))
        #expect(WeightReconciler.importedSamples([uuid(1), uuid(3)], afterFullImport: [sample(1), sample(2), own])
            == [uuid(1), uuid(2)])
        // Nothing from other sources (weight reading may be off): kept.
        #expect(WeightReconciler.importedSamples([uuid(1), uuid(3)], afterFullImport: [own]) == [uuid(1), uuid(3)])
        #expect(WeightReconciler.importedSamples([uuid(1)], afterFullImport: []) == [uuid(1)])
    }
}
