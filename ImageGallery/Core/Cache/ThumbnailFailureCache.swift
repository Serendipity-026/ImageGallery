import Foundation

/// Keep filesystem checks off the main actor. Capture the revision before
/// decoding so a replacement during a failed render can be retried immediately.
actor ThumbnailFailureCache {
    nonisolated struct Attempt: Sendable {
        fileprivate let key: Key
        let revision: LocalFileRevision?
    }

    fileprivate nonisolated struct Key: Hashable, Sendable {
        let path: String
        let pixelSize: Int
    }

    private struct Failure {
        let revision: LocalFileRevision?
        let expires: ContinuousClock.Instant
    }

    private var entries: [Key: Failure] = [:]
    private let capacity: Int

    init(capacity: Int = 512) {
        self.capacity = max(1, capacity)
    }

    func begin(_ url: URL, pixelSize: Int) -> Attempt? {
        let key = Key(path: url.standardizedFileURL.path, pixelSize: pixelSize)
        let revision = LocalFileRevision(url)
        if let failure = entries[key] {
            if failure.expires > .now, failure.revision == revision { return nil }
            entries[key] = nil
        }
        return Attempt(key: key, revision: revision)
    }

    func record(_ attempt: Attempt) {
        guard !Task.isCancelled else { return }
        if entries.count >= capacity, entries[attempt.key] == nil,
           let oldest = entries.min(by: { $0.value.expires < $1.value.expires }) {
            entries[oldest.key] = nil
        }
        entries[attempt.key] = Failure(revision: attempt.revision, expires: .now + .seconds(600))
    }
}
