import Foundation
import SwiftData

extension ModelContext {
    /// Runs an edit with the editing window's undo manager attached, so the
    /// change lands on that window's undo stack. All windows share the main
    /// context; on iPad two windows can be active at once, so adopting the
    /// manager only on activation isn't enough.
    func edit<Result>(undoManager: UndoManager?, _ body: () throws -> Result) rethrows -> Result {
        if let undoManager {
            self.undoManager = undoManager
        }
        return try body()
    }
}
