import AppKit
import Foundation
import os

/// Schedules thumbnail work independently of SwiftUI cell lifetimes.
///
/// A grid cell may be recreated while another cell is already decoding the
/// same URL and size. Keeping that work here makes the decode shareable and
/// lets the visible grid win over startup/background work.
enum ThumbnailRequestPriority: Int, Sendable {
    // A cache-only miss must never satisfy a real decode request. Assign
    // the lowest priority so every source-capable consumer supersedes it.
    case cachedWarmup = -1
    case warmup
    case prefetch
    case visible

    nonisolated var taskPriority: TaskPriority {
        switch self {
        case .cachedWarmup, .warmup: .background
        case .prefetch: .utility
        case .visible: .userInitiated
        }
    }
}

// Sync discipline: all in-flight bookkeeping lives in `state` behind one OSAllocatedUnfairLock; decode closures are immutable @Sendable values.
nonisolated final class ThumbnailRequestPipeline: @unchecked Sendable {
    static let shared = ThumbnailRequestPipeline(
        decode: ImageLoader.decodeAndCache,
        diskImage: DiskThumbnailCache.shared.image
    )

    private struct RequestKey: Hashable, Sendable {
        let url: URL
        let maxPixelSize: Int
        let usesDiskCache: Bool
    }

    private struct InFlight {
        let token: UUID
        let priority: ThumbnailRequestPriority
        let task: Task<NSImage?, Never>
        var consumers = 1
    }

    private struct State {
        var inFlight: [RequestKey: InFlight] = [:]
    }

    private let state = OSAllocatedUnfairLock(initialState: State())
    private let decode: @Sendable (URL, CGFloat) -> NSImage?
    private let diskImage: @Sendable (URL, CGFloat) -> NSImage?
    private let decodeLimiter: ThumbnailDecodeLimiter

    init(
        decode: @escaping @Sendable (URL, CGFloat) -> NSImage?,
        diskImage: @escaping @Sendable (URL, CGFloat) -> NSImage? = { _, _ in nil },
        maximumConcurrentDecodes: Int = 4
    ) {
        self.decode = decode
        self.diskImage = diskImage
        self.decodeLimiter = ThumbnailDecodeLimiter(permits: maximumConcurrentDecodes)
    }

    /// Returns a cached image or joins the same-priority decode already running
    /// for this URL/size pair. A foreground request replaces speculative work
    /// so visible cells do not queue behind warmup/prefetch work.
    func image(
        for url: URL,
        maxPixelSize: CGFloat,
        priority: ThumbnailRequestPriority,
        usesDiskCache: Bool = true
    ) async -> NSImage? {
        guard !Task.isCancelled else { return nil }
        if let cached = ThumbnailCache.shared.get(url: url, maxPixelSize: maxPixelSize) {
            return cached
        }

        let key = RequestKey(
            url: url,
            maxPixelSize: Int(maxPixelSize.rounded()),
            usesDiskCache: usesDiskCache
        )
        let resolution = state.withLock { state -> (request: InFlight, superseded: InFlight?) in
            if let existing = state.inFlight[key], existing.priority.rawValue >= priority.rawValue {
                state.inFlight[key]?.consumers += 1
                return (existing, nil)
            }

            let superseded = state.inFlight[key]
            let token = UUID()
            let decode = self.decode
            let diskImage = self.diskImage
            let decodeLimiter = self.decodeLimiter
            let task = Task<NSImage?, Never>.detached(priority: priority.taskPriority) {
                guard !Task.isCancelled else { return nil }
                if let cached = ThumbnailCache.shared.get(url: url, maxPixelSize: maxPixelSize) {
                    return cached
                }
                guard !Task.isCancelled else { return nil }

                let ticket = UUID()
                guard await decodeLimiter.acquire(ticket: ticket, priority: priority) else { return nil }
                defer { Task { await decodeLimiter.release() } }
                guard !Task.isCancelled else { return nil }

                // Disk reads and PNG decoding stay inside the detached request
                // task. A SwiftUI cell often starts this call from MainActor;
                // loading an NSImage from disk there would make fast scrolling
                // hitch even when the persistent thumbnail cache is warm.
                return autoreleasepool {
                    if usesDiskCache, let cached = diskImage(url, maxPixelSize) {
                        guard !Task.isCancelled else { return nil }
                        ThumbnailCache.shared.set(cached, url: url, maxPixelSize: maxPixelSize)
                        return cached
                    }
                    guard !Task.isCancelled, priority != .cachedWarmup else { return nil }
                    return decode(url, maxPixelSize)
                }
            }
            let request = InFlight(token: token, priority: priority, task: task)
            state.inFlight[key] = request
            return (request, superseded)
        }
        // A visible cell must not queue behind a warmup/prefetch decode. The
        // old task may be inside non-interruptible ImageIO work, but removing
        // it from the in-flight map lets the foreground request start promptly.
        resolution.superseded?.task.cancel()

        // A recycled cell must relinquish its slot, but another cell or
        // window can still be waiting on this exact rendition.
        let request = resolution.request
        let image = await withTaskCancellationHandler {
            await request.task.value
        } onCancel: {
            let orphan = self.state.withLock { state -> Task<NSImage?, Never>? in
                guard state.inFlight[key]?.token == request.token else { return nil }
                state.inFlight[key]?.consumers -= 1
                guard state.inFlight[key]?.consumers == 0 else { return nil }
                return state.inFlight.removeValue(forKey: key)?.task
            }
            orphan?.cancel()
        }
        state.withLock { state in
            if state.inFlight[key]?.token == resolution.request.token {
                state.inFlight[key] = nil
            }
        }
        return Task.isCancelled ? nil : image
    }

    /// Releases speculative work first when macOS reports memory pressure.
    /// Visible requests are allowed to finish so the grid does not flash back
    /// to placeholders during a short pressure event.
    func cancelSpeculativeRequests() {
        let tasks = state.withLock { state -> [Task<NSImage?, Never>] in
            let speculative = state.inFlight.filter { $0.value.priority != .visible }
            for key in speculative.keys {
                state.inFlight[key] = nil
            }
            return speculative.values.map(\.task)
        }
        tasks.forEach { $0.cancel() }
    }

    /// Cancels a single warmup/prefetch request. A visible request for the
    /// same key is never removed, which keeps AppKit's prefetch cancellation
    /// from blanking a cell that has just scrolled on screen.
    func cancelSpeculativeRequest(
        for url: URL,
        maxPixelSize: CGFloat,
        usesDiskCache: Bool = true
    ) {
        let key = RequestKey(
            url: url,
            maxPixelSize: Int(maxPixelSize.rounded()),
            usesDiskCache: usesDiskCache
        )
        let task = state.withLock { state -> Task<NSImage?, Never>? in
            guard let request = state.inFlight[key],
                  request.priority != .visible else { return nil }
            state.inFlight[key] = nil
            return request.task
        }
        task?.cancel()
    }

    /// Cancels one exact request regardless of priority. This is reserved for
    /// callers that know the request is no longer visible, such as a viewer
    /// selection changing before its replacement preview has decoded.
    func cancelRequest(
        for url: URL,
        maxPixelSize: CGFloat,
        usesDiskCache: Bool = true
    ) {
        let key = RequestKey(
            url: url,
            maxPixelSize: Int(maxPixelSize.rounded()),
            usesDiskCache: usesDiskCache
        )
        let task = state.withLock { state -> Task<NSImage?, Never>? in
            let task = state.inFlight.removeValue(forKey: key)?.task
            return task
        }
        task?.cancel()
    }
}

/// Async semaphore for the actual disk/decode section. It prevents a large
/// LazyVGrid from turning every visible placeholder into concurrent ImageIO
/// work while avoiding blocked worker threads for queued requests.
private actor ThumbnailDecodeLimiter {
    private struct Waiter {
        let priority: ThumbnailRequestPriority
        let order: UInt64
        let continuation: CheckedContinuation<Bool, Never>
    }

    private var permits: Int
    /// Keep half the decode slots available for a newly visible cell whenever the
    /// pipeline has enough parallelism to do so. Grid prefetch is valuable,
    /// but it must never make a photo that just scrolled on screen wait behind
    /// four speculative ImageIO decodes.
    private let reservedVisiblePermits: Int
    private var waiters: [UUID: Waiter] = [:]
    private var nextOrder: UInt64 = 0

    init(permits: Int) {
        self.permits = max(1, permits)
        reservedVisiblePermits = max(0, permits / 2)
    }

    func acquire(ticket: UUID, priority: ThumbnailRequestPriority) async -> Bool {
        if canAcquireImmediately(priority: priority) {
            permits -= 1
            return true
        }
        return await withTaskCancellationHandler(operation: {
            await withCheckedContinuation { continuation in
                if Task.isCancelled {
                    continuation.resume(returning: false)
                } else {
                    waiters[ticket] = Waiter(
                        priority: priority,
                        order: nextOrder,
                        continuation: continuation
                    )
                    nextOrder &+= 1
                }
            }
        }, onCancel: {
            Task { await self.cancelWaiter(ticket: ticket) }
        })
    }

    func release() {
        let nextTicket = nextEligibleWaiter()
        if let nextTicket,
           let waiter = waiters.removeValue(forKey: nextTicket) {
            waiter.continuation.resume(returning: true)
        } else {
            permits += 1
        }
    }

    private func canAcquireImmediately(priority: ThumbnailRequestPriority) -> Bool {
        guard permits > 0 else { return false }
        return priority == .visible || permits > reservedVisiblePermits
    }

    /// The released slot goes to a visible request first. Speculative work can
    /// reuse it only when doing so still leaves the foreground reservation.
    private func nextEligibleWaiter() -> UUID? {
        let allowsSpeculativeWork = permits >= reservedVisiblePermits
        return waiters
            .filter { _, waiter in
                waiter.priority == .visible || allowsSpeculativeWork
            }
            .max { lhs, rhs in
                if lhs.value.priority.rawValue != rhs.value.priority.rawValue {
                    return lhs.value.priority.rawValue < rhs.value.priority.rawValue
                }
                return lhs.value.order > rhs.value.order
            }?.key
    }

    private func cancelWaiter(ticket: UUID) {
        waiters.removeValue(forKey: ticket)?.continuation.resume(returning: false)
    }
}
