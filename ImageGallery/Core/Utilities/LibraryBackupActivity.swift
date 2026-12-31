import Foundation

/// Coordinates a short app-local read-only window while a backup captures the
/// library. A file mutation either completes before it opens or is declined.
nonisolated enum LibraryBackupActivity {
    private static let condition = NSCondition()
    nonisolated(unsafe) private static var isBackupActive = false
    nonisolated(unsafe) private static var activeFileMutations = 0

    static func begin() -> Bool {
        condition.lock()
        defer { condition.unlock() }
        guard !isBackupActive else { return false }
        isBackupActive = true
        while activeFileMutations > 0 {
            condition.wait()
        }
        return true
    }

    static func end() {
        condition.lock()
        isBackupActive = false
        condition.broadcast()
        condition.unlock()
    }

    static func performFileMutation<T>(_ operation: () throws -> T) throws -> T {
        condition.lock()
        guard !isBackupActive else {
            condition.unlock()
            throw PhotoStorageError.backupInProgress
        }
        activeFileMutations += 1
        condition.unlock()
        defer {
            condition.lock()
            activeFileMutations -= 1
            if activeFileMutations == 0 { condition.broadcast() }
            condition.unlock()
        }
        return try operation()
    }
}
