//
//  RecycleBinMetadataTransaction.swift
//  ImageGallery
//

import Foundation

/// Applies a batch metadata change and compensates only entries owned by that
/// batch when persistence fails. Keeping it independent from SwiftData makes
/// the failure boundary deterministic in tests.
@MainActor
struct RecycleBinMetadataTransaction {
    struct Entry {
        let apply: () -> Void
        let restore: () -> Void
    }

    static func run(entries: [Entry], save: () -> Bool) -> Bool {
        for entry in entries {
            entry.apply()
        }
        guard save() else {
            for entry in entries.reversed() {
                entry.restore()
            }
            return false
        }
        return true
    }
}
