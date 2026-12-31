import Foundation

nonisolated struct LocalFileRevision: Equatable, Sendable {
    let modified: Date
    let size: UInt64
    let fileNumber: UInt64

    init?(_ url: URL) {
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: url.path),
              let modified = attributes[.modificationDate] as? Date,
              let size = attributes[.size] as? NSNumber else { return nil }
        self.modified = modified
        self.size = size.uint64Value
        fileNumber = (attributes[.systemFileNumber] as? NSNumber)?.uint64Value ?? 0
    }
}
