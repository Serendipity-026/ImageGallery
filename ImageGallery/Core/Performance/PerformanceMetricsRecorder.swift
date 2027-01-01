import Foundation
import os

/// Opt-in aggregate measurements for isolated Phase 7 runs.
///
/// Production launches do not provide a metrics file and pay only one nil
/// check. The payload contains stable operation names and aggregate durations;
/// photo URLs, file names, and other user content are never recorded.
// Sync discipline: samples, intervals and session flags live in `state` guarded by one OSAllocatedUnfairLock.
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

    private struct MemorySample: Codable, Sendable {
        let stage: String
        let elapsed: Double
        let physicalBytes: UInt64
        let peakBytes: UInt64
        let cachedBytes: Int
        let entries: Int
        let repeats: Int
        let repeatPlaceholders: Int
        let evictions: Int
    }

    private struct State: Sendable {
        var samples: [MemorySample] = []
        var startupSamples: [MemorySample] = []
        var gridSamples: [MemorySample] = []
        var runningSession = false
        var intervals: [String: Aggregate] = [:]
        var events: [String: Int] = [:]
        var sweeping = false
        var seenGridPhotos = Set<UUID>()
        var startupBeganAt: UInt64?
        var activeLoads: [String: Int] = [:]
        var viewerExit: Interval?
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

        let startupSamples: [MemorySample]?
        let gridSamples: [MemorySample]?
        let samples: [MemorySample]?
        let peakPhysicalBytes: UInt64?
        let schemaVersion: Int
        let intervals: [String: IntervalSummary]
        let events: [String: Int]
        let memoryThumbnailCache: MemoryCache
        let diskThumbnailCache: DiskCache
    }

    static let shared = PerformanceMetricsRecorder()

    private let outputURL: URL?
    let gridSweepRequested: Bool
    private let state = OSAllocatedUnfairLock(initialState: State())

    private init() {
        outputURL = AppRuntimeEnvironment.performanceMetricsFileURL()
        gridSweepRequested = outputURL != nil && ProcessInfo.processInfo.arguments.contains("-performance-grid-sweep")
    }

    func setGridSweepActive(_ active: Bool) {
        state.withLock { $0.sweeping = active }
    }

    func beginGridWork() -> Interval? {
        guard outputURL != nil, !gridSweepRequested || state.withLock({ $0.sweeping }) else { return nil }
        return beginInterval()
    }

    func recordFrameGap(_ nanoseconds: UInt64) {
        state.withLock { state in
            state.intervals["GridFrameGap", default: Aggregate()].append(nanoseconds)
            if nanoseconds > 25_000_000 { state.events["GridOver25ms", default: 0] += 1 }
            if nanoseconds > 50_000_000 { state.events["GridOver50ms", default: 0] += 1 }
        }
    }

    func beginStartup() {
        guard outputURL != nil else { return }
        state.withLock { $0.startupBeganAt = DispatchTime.now().uptimeNanoseconds }
    }

    @discardableResult
    func startupMilestone(_ name: String) -> Bool {
        guard outputURL != nil else { return false }
        let first = state.withLock { state in
            guard let start = state.startupBeganAt, state.intervals[name] == nil else { return false }
            state.intervals[name, default: Aggregate()].append(DispatchTime.now().uptimeNanoseconds - start)
            return true
        }
        if first { sampleMemory(name, startup: true) }
        return first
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

    func recordEvent(_ name: String, count: Int = 1) {
        guard outputURL != nil else { return }
        state.withLock { state in
            state.events[name, default: 0] += count
            if state.viewerExit != nil, name == "LibrarySidebarBuild" || name == "SidebarMoveMenuBuild" {
                state.events["Return" + name, default: 0] += count
            }
        }
    }

    // IDs only classify first and repeated cell requests in opt-in runs.
    // The metrics file contains aggregate counts only.
    func recordGridThumbnailRequest(id: UUID, placeholder: Bool) {
        guard outputURL != nil else { return }
        state.withLock { state in
            let repeated = !state.seenGridPhotos.insert(id).inserted
            state.events[repeated ? "GridRepeat" : "GridFirst", default: 0] += 1
            if placeholder {
                state.events[repeated ? "GridRepeatPlaceholder" : "GridFirstPlaceholder", default: 0] += 1
            }
        }
    }

    // Measure outstanding grid requests, not the number of occupied decoder threads.
    struct ThumbnailInterval: Sendable {
        fileprivate let start: Interval
        fileprivate let group: String
    }

    func beginThumbnail(_ url: URL) -> ThumbnailInterval? {
        guard let start = beginInterval() else { return nil }
        let ext = url.pathExtension.lowercased()
        let group = ["jpg", "mp4", "mp3", "m4a", "pdf", "md"].contains(ext) ? ext : "other"
        state.withLock { state in
            state.activeLoads[group, default: 0] += 1
            let active = state.activeLoads.values.filter { $0 > 0 }.count
            state.events["PeakFormats", default: 0] = max(active, state.events["PeakFormats"] ?? 0)
        }
        return ThumbnailInterval(start: start, group: group)
    }

    func finishThumbnail(_ interval: ThumbnailInterval?, assigned: Bool) {
        guard let interval else { return }
        let group = interval.group
        state.withLock { $0.activeLoads[group, default: 0] -= 1 }
        if assigned { endInterval(interval.start, name: "GridAssigned-" + group) }
        else { recordEvent("GridDiscarded-" + group) }
    }

    func beginViewerExit() {
        guard let start = beginInterval() else { return }
        state.withLock { $0.viewerExit = start }
    }

    func finishViewerExit() {
        guard outputURL != nil else { return }
        let start = state.withLock { state in
            defer { state.viewerExit = nil }
            return state.viewerExit
        }
        endInterval(start, name: "ViewerReturnTransition")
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

    func beginMemorySession() -> Bool {
        guard outputURL != nil, ProcessInfo.processInfo.arguments.contains("-performance-memory-session") else { return false }
        return state.withLock {
            guard !$0.runningSession else { return false }
            $0.runningSession = true
            return true
        }
    }

    // Keep substeps separate from the fixed session sequence. Only the
    // isolated grid benchmarks collect them, with a bound for long sessions.
    func sampleGridMemory(_ stage: String) {
        guard outputURL != nil, gridSweepRequested || state.withLock({ $0.runningSession }) else { return }
        sampleMemory(stage, grid: true)
    }

    func recordRendition(url: URL, bytes: Int) {
        guard outputURL != nil else { return }
        let ext = url.pathExtension.lowercased()
        let kind = ["mp4", "jpg", "md", "pdf", "m4a", "mp3"].contains(ext) ? ext : "other"
        state.withLock { state in
            state.events["RenditionCount-" + kind, default: 0] += 1
            state.events["RenditionBytes-" + kind, default: 0] += bytes
            let key = "RenditionMaxBytes-" + kind
            state.events[key] = max(bytes, state.events[key] ?? 0)
        }
    }

    func sampleMemory(_ stage: String, startup: Bool = false, grid: Bool = false) {
        guard outputURL != nil, let usage = memoryUsage() else { return }
        let cache = ThumbnailCache.shared.occupancy
        let now = DispatchTime.now().uptimeNanoseconds
        state.withLock { state in
            let elapsed = Double(now - (state.startupBeganAt ?? now)) / 1e9
            let sample = MemorySample(stage: stage, elapsed: elapsed,
                physicalBytes: usage.ri_phys_footprint, peakBytes: usage.ri_lifetime_max_phys_footprint,
                cachedBytes: cache.bytes, entries: cache.count,
                repeats: state.events["GridRepeat", default: 0],
                repeatPlaceholders: state.events["GridRepeatPlaceholder", default: 0],
                evictions: ThumbnailCache.shared.metrics.evictions)
            if grid {
                if state.gridSamples.count < 2048 { state.gridSamples.append(sample) }
            } else if startup { state.startupSamples.append(sample) }
            else { state.samples.append(sample) }
        }
    }

    private func memoryUsage() -> rusage_info_v4? {
        var usage = rusage_info_v4()
        let status = withUnsafeMutablePointer(to: &usage) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(getpid(), RUSAGE_INFO_V4, $0)
            }
        }
        return status == 0 ? usage : nil
    }

    func flush() {
        guard let outputURL else { return }
        let peakPhysicalBytes = memoryUsage()?.ri_lifetime_max_phys_footprint
        let snapshot = state.withLock { state in
            let memoryCache = ThumbnailCache.shared.metrics
            let diskCache = DiskThumbnailCache.shared.metrics
            return Snapshot(
                startupSamples: state.startupSamples.isEmpty ? nil : state.startupSamples,
                gridSamples: state.gridSamples.isEmpty ? nil : state.gridSamples,
                samples: state.samples.isEmpty ? nil : state.samples,
                peakPhysicalBytes: peakPhysicalBytes,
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
