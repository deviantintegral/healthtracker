import Foundation
import HealthCore
import HealthStore
import SwiftData
import Testing
@testable import HealthTracker

/// Filling the profile from Apple Health, as the welcome's Connect and
/// Settings' Fill from Apple Health do.
@MainActor
struct ProfileFillTests {
    private let container = AppStore.makeContainer(.inMemory)
    private let undoManager = UndoManager()
    private let health = BodyProfile(
        birthDate: Date(timeIntervalSince1970: 0), sex: .male, heightCentimetres: 180)

    private var context: ModelContext { container.mainContext }

    @Test func fillsEmptyFieldsKeepsSavedOnesAndUndoesInOneStep() throws {
        context.edit(undoManager: nil) {
            try? UserProfile.update(in: context) { $0.heightCentimetres = 168 }
        }

        context.fillProfile(from: health, undoManager: undoManager)

        let filled = try UserProfile.bodyProfile(in: context)
        #expect(filled == BodyProfile(birthDate: health.birthDate, sex: .male, heightCentimetres: 168))
        #expect(undoManager.undoActionName == "Update Profile")

        undoManager.undo()
        #expect(try UserProfile.bodyProfile(in: context) == BodyProfile(heightCentimetres: 168))
        #expect(!undoManager.canUndo)
    }

    @Test func nothingFromHealthWritesNothing() throws {
        context.fillProfile(from: BodyProfile(), undoManager: undoManager)

        #expect(try UserProfile.current(in: context) == nil)
        #expect(!undoManager.canUndo)
    }
}
