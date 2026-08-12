import Foundation
import os

/// Opt-in aggregate measurements for isolated Phase 7 runs.
///
/// Production launches do not provide a metrics file and pay only one nil
/// check. The payload contains stable operation names and aggregate durations;
/// photo URLs, file names, and other user content are never recorded.
nonisolated final class PerformanceMetricsRecorder: @unchecked Sendable {
    struct Interval: Sendable {
        fileprivate let startNanoseconds: UInt64
    }

    private struct Aggregate: Codable, Sendable {
        var count = 0
        var totalNanoseconds: UInt64 = 0
        var minimumNanoseconds: UInt64 = .max
        var maximumNanoseconds: UInt64 = 0

        mutating func append(_ duration: UInt64) {
            count += 1
            totalNanoseconds += duration
            minimumNanoseconds = min(minimumNanoseconds, duration)
            maximumNanoseconds = max(maximumNanoseconds, duration)
        }
    }

    private struct State: Sendable {
        var intervals: [String: Aggregate] = [:]
        var events: [String: Int] = [:]
        var viewerRequestedAt: UInt64?
    }

    private struct IntervalSummary: Codable, Sendable {
        let count: Int
        let totalNanoseconds: UInt64
        let minimumNanoseconds: UInt64
        let meanNanoseconds: UInt64
        let maximumNanoseconds: UInt64
    }

    private struct Snapshot: Codable, Sendable {
        struct MemoryCache: Codable, Sendable {
            let hits: Int
            let misses: Int
            let evictions: Int
        }

        struct DiskCache: Codable, Sendable {
            let hits: Int
            let misses: Int
            let writes: Int
            let trimmedBytes: Int
        }

        let schemaVersion: Int
        let intervals: [String: IntervalSummary]
        let events: [String: Int]
        let memoryThumbnailCache: MemoryCache
        let diskThumbnailCache: DiskCache
    }

    static let shared = PerformanceMetricsRecorder()

    private let outputURL: URL?
    private let state = OSAllocatedUnfairLock(initialState: State())

    private init() {
        outputURL = AppRuntimeEnvironment.performanceMetricsFileURL()
    }

    func beginInterval() -> Interval? {
        guard outputURL != nil else { return nil }
        return Interval(startNanoseconds: DispatchTime.now().uptimeNanoseconds)
    }

    func endInterval(_ interval: Interval?, name: String) {
        guard let interval else { return }
        let now = DispatchTime.now().uptimeNanoseconds
        let duration = now >= interval.startNanoseconds ? now - interval.startNanoseconds : 0
        state.withLock { state in
            state.intervals[name, default: Aggregate()].append(duration)
        }
    }

    func recordEvent(_ name: String) {
        guard outputURL != nil else { return }
        state.withLock { $0.events[name, default: 0] += 1 }
    }

    func recordViewerRequested() {
        guard outputURL != nil else { return }
        let now = DispatchTime.now().uptimeNanoseconds
        state.withLock { state in
            state.events["ViewerRequested", default: 0] += 1
            state.viewerRequestedAt = now
        }
    }

    func recordViewerPresented() {
        guard outputURL != nil else { return }
        let now = DispatchTime.now().uptimeNanoseconds
        state.withLock { state in
            state.events["ViewerPresented", default: 0] += 1
            if let requestedAt = state.viewerRequestedAt, now >= requestedAt {
                state.intervals["ViewerPresentationLatency", default: Aggregate()]
                    .append(now - requestedAt)
            }
            state.viewerRequestedAt = nil
        }
    }

    func flush() {
        guard let outputURL else { return }
        let snapshot = state.withLock { state in
            let memoryCache = ThumbnailCache.shared.metrics
            let diskCache = DiskThumbnailCache.shared.metrics
            return Snapshot(
                schemaVersion: 1,
                intervals: state.intervals.mapValues { aggregate in
                    IntervalSummary(
                        count: aggregate.count,
                        totalNanoseconds: aggregate.totalNanoseconds,
                        minimumNanoseconds: aggregate.minimumNanoseconds == .max
                            ? 0 : aggregate.minimumNanoseconds,
                        meanNanoseconds: aggregate.count > 0
                            ? aggregate.totalNanoseconds / UInt64(aggregate.count) : 0,
                        maximumNanoseconds: aggregate.maximumNanoseconds
                    )
                },
                events: state.events,
                memoryThumbnailCache: Snapshot.MemoryCache(
                    hits: memoryCache.hits,
                    misses: memoryCache.misses,
                    evictions: memoryCache.evictions
                ),
                diskThumbnailCache: Snapshot.DiskCache(
                    hits: diskCache.hits,
                    misses: diskCache.misses,
                    writes: diskCache.writes,
                    trimmedBytes: diskCache.trimmedBytes
                )
            )
        }
        do {
            try FileManager.default.createDirectory(
                at: outputURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            try encoder.encode(snapshot).write(to: outputURL, options: .atomic)
        } catch {
            Logger.cache.error(
                "Performance metrics write failed: \(error.localizedDescription, privacy: .private)"
            )
        }
    }
}
