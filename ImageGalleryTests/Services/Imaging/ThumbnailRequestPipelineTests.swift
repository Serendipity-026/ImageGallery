import AppKit
import Foundation
import os
import Testing
@testable import ImageGallery

struct ThumbnailRequestPipelineTests {
    @Test func identicalRequestsShareOneDecode() async {
        let count = OSAllocatedUnfairLock(initialState: 0)
        let pipeline = ThumbnailRequestPipeline { _, _ in
            count.withLock { $0 += 1 }
            Thread.sleep(forTimeInterval: 0.05)
            return NSImage(size: NSSize(width: 12, height: 12))
        }
        let url = URL(fileURLWithPath: "/tmp/pipeline_\(UUID().uuidString).jpg")

        async let firstVisible = pipeline.image(
            for: url,
            maxPixelSize: 256,
            priority: ThumbnailRequestPriority.visible
        )
        async let secondVisible = pipeline.image(
            for: url,
            maxPixelSize: 256,
            priority: ThumbnailRequestPriority.visible
        )

        #expect(await firstVisible != nil)
        #expect(await secondVisible != nil)
        #expect(count.withLock { $0 } == 1)
    }

    @Test func recyclingOneCellDoesNotCancelOtherConsumer() async {
        let count = OSAllocatedUnfairLock(initialState: 0)
        let release = DispatchSemaphore(value: 0)
        let pipeline = ThumbnailRequestPipeline { _, _ in
            count.withLock { $0 += 1 }
            #expect(release.wait(timeout: .now() + 5) == .success)
            return Task.isCancelled ? nil : NSImage(size: NSSize(width: 20, height: 20))
        }
        let url = URL(fileURLWithPath: "/tmp/shared-\(UUID()).jpg")
        let cell = Task { await pipeline.image(for: url, maxPixelSize: 512, priority: .visible) }
        let deadline = ContinuousClock.now + .seconds(2)
        while count.withLock({ $0 }) == 0 && ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(5))
        }
        let other = Task { await pipeline.image(for: url, maxPixelSize: 512, priority: .visible) }
        try? await Task.sleep(for: .milliseconds(20))
        other.cancel()
        release.signal()
        release.signal()
        #expect(await other.value == nil)
        #expect(await cell.value != nil)
        #expect(count.withLock { $0 } == 1)
    }

    @Test func cancellingLastConsumerCancelsDetachedDecode() async {
        let started = OSAllocatedUnfairLock(initialState: false)
        let cancelled = OSAllocatedUnfairLock(initialState: false)
        let release = DispatchSemaphore(value: 0)
        let pipeline = ThumbnailRequestPipeline { _, _ in
            started.withLock { $0 = true }
            #expect(release.wait(timeout: .now() + 5) == .success)
            cancelled.withLock { $0 = Task.isCancelled }
            return nil
        }
        let url = URL(fileURLWithPath: "/tmp/orphan-\(UUID()).jpg")
        let consumer = Task {
            await pipeline.image(for: url, maxPixelSize: 512, priority: .visible)
        }
        let deadline = ContinuousClock.now + .seconds(2)
        while !started.withLock({ $0 }) && ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(5))
        }
        #expect(started.withLock { $0 })
        consumer.cancel()
        release.signal()
        _ = await consumer.value
        #expect(cancelled.withLock { $0 })
    }

    @Test func cachedWarmupMissSkipsOriginalWithoutBlockingVisibleDecode() async {
        let decodes = OSAllocatedUnfairLock(initialState: 0)
        let pipeline = ThumbnailRequestPipeline(decode: { _, _ in
            decodes.withLock { $0 += 1 }
            return NSImage(size: NSSize(width: 8, height: 8))
        })
        let url = URL(fileURLWithPath: "/tmp/missing-\(UUID()).jpg")
        let miss = await pipeline.image(for: url, maxPixelSize: 512, priority: .cachedWarmup)
        #expect(miss == nil)
        #expect(decodes.withLock { $0 } == 0)
        let visible = await pipeline.image(for: url, maxPixelSize: 512, priority: .visible)
        #expect(visible != nil)
        #expect(decodes.withLock { $0 } == 1)
    }

    @Test func diskCacheHitAvoidsSourceDecode() async {
        let decodeCount = OSAllocatedUnfairLock(initialState: 0)
        let diskReadCount = OSAllocatedUnfairLock(initialState: 0)
        let diskReadRanOnMainThread = OSAllocatedUnfairLock(initialState: false)
        let pipeline = ThumbnailRequestPipeline(
            decode: { _, _ in
                decodeCount.withLock { $0 += 1 }
                return NSImage(size: NSSize(width: 12, height: 12))
            },
            diskImage: { _, _ in
                diskReadCount.withLock { $0 += 1 }
                diskReadRanOnMainThread.withLock { $0 = Thread.isMainThread }
                return NSImage(size: NSSize(width: 24, height: 24))
            }
        )
        let url = URL(fileURLWithPath: "/tmp/pipeline-disk-\(UUID().uuidString).jpg")

        let image = await pipeline.image(
            for: url,
            maxPixelSize: 256,
            priority: .visible
        )

        #expect(image?.size == NSSize(width: 24, height: 24))
        #expect(diskReadCount.withLock { $0 } == 1)
        #expect(!diskReadRanOnMainThread.withLock { $0 })
        #expect(decodeCount.withLock { $0 } == 0)
    }

    @Test func limitsConcurrentDiskAndSourceDecodes() async {
        let active = OSAllocatedUnfairLock(initialState: 0)
        let peak = OSAllocatedUnfairLock(initialState: 0)
        let pipeline = ThumbnailRequestPipeline(
            decode: { _, _ in
                active.withLock { value in
                    value += 1
                    let currentActiveDecodes = value
                    peak.withLock { $0 = max($0, currentActiveDecodes) }
                }
                Thread.sleep(forTimeInterval: 0.03)
                active.withLock { $0 -= 1 }
                return NSImage(size: NSSize(width: 12, height: 12))
            },
            maximumConcurrentDecodes: 2
        )
        let urls = (0..<6).map { URL(fileURLWithPath: "/tmp/limited-\($0)-\(UUID().uuidString).jpg") }

        await withTaskGroup(of: NSImage?.self) { group in
            for url in urls {
                group.addTask {
                    await pipeline.image(for: url, maxPixelSize: 256, priority: .visible)
                }
            }
            for await _ in group { }
        }

        #expect(peak.withLock { $0 } <= 2)
    }

    @Test func cancellingSpeculativeRequestStopsQueuedDecode() async {
        let decodedURLs = OSAllocatedUnfairLock(initialState: Set<URL>())
        let pipeline = ThumbnailRequestPipeline(
            decode: { url, _ in
                _ = decodedURLs.withLock { $0.insert(url) }
                Thread.sleep(forTimeInterval: 0.08)
                return NSImage(size: NSSize(width: 12, height: 12))
            },
            maximumConcurrentDecodes: 1
        )
        let blockerURL = URL(fileURLWithPath: "/tmp/pipeline-blocker-\(UUID().uuidString).jpg")
        let cancelledURL = URL(fileURLWithPath: "/tmp/pipeline-cancelled-\(UUID().uuidString).jpg")

        let blocker = Task {
            await pipeline.image(for: blockerURL, maxPixelSize: 256, priority: .visible)
        }
        try? await Task.sleep(for: .milliseconds(10))
        let speculative = Task {
            await pipeline.image(for: cancelledURL, maxPixelSize: 256, priority: .prefetch)
        }
        try? await Task.sleep(for: .milliseconds(10))
        pipeline.cancelSpeculativeRequest(for: cancelledURL, maxPixelSize: 256)

        _ = await blocker.value
        #expect(await speculative.value == nil)
        #expect(!decodedURLs.withLock { $0.contains(cancelledURL) })
    }

    @Test func cancellationMatchesTheNoDiskCacheRequestKeyUsedByViewerPreviews() async {
        let decodedURLs = OSAllocatedUnfairLock(initialState: Set<URL>())
        let pipeline = ThumbnailRequestPipeline(
            decode: { url, _ in
                _ = decodedURLs.withLock { $0.insert(url) }
                Thread.sleep(forTimeInterval: 0.08)
                return NSImage(size: NSSize(width: 12, height: 12))
            },
            maximumConcurrentDecodes: 1
        )
        let blockerURL = URL(fileURLWithPath: "/tmp/pipeline-viewer-blocker-\(UUID().uuidString).jpg")
        let cancelledURL = URL(fileURLWithPath: "/tmp/pipeline-viewer-cancelled-\(UUID().uuidString).jpg")

        let blocker = Task {
            await pipeline.image(for: blockerURL, maxPixelSize: 2_048, priority: .visible, usesDiskCache: false)
        }
        try? await Task.sleep(for: .milliseconds(10))
        let speculative = Task {
            await pipeline.image(for: cancelledURL, maxPixelSize: 2_048, priority: .prefetch, usesDiskCache: false)
        }
        try? await Task.sleep(for: .milliseconds(10))
        pipeline.cancelSpeculativeRequest(
            for: cancelledURL,
            maxPixelSize: 2_048,
            usesDiskCache: false
        )

        _ = await blocker.value
        #expect(await speculative.value == nil)
        #expect(!decodedURLs.withLock { $0.contains(cancelledURL) })
    }

    @Test func explicitCancellationStopsAQueuedVisibleDecode() async {
        let decodedURLs = OSAllocatedUnfairLock(initialState: Set<URL>())
        let pipeline = ThumbnailRequestPipeline(
            decode: { url, _ in
                _ = decodedURLs.withLock { $0.insert(url) }
                Thread.sleep(forTimeInterval: 0.08)
                return NSImage(size: NSSize(width: 12, height: 12))
            },
            maximumConcurrentDecodes: 1
        )
        let blockerURL = URL(fileURLWithPath: "/tmp/pipeline-visible-blocker-\(UUID().uuidString).jpg")
        let cancelledURL = URL(fileURLWithPath: "/tmp/pipeline-visible-cancelled-\(UUID().uuidString).jpg")

        let blocker = Task {
            await pipeline.image(for: blockerURL, maxPixelSize: 2_048, priority: .visible, usesDiskCache: false)
        }
        try? await Task.sleep(for: .milliseconds(10))
        let visible = Task {
            await pipeline.image(for: cancelledURL, maxPixelSize: 2_048, priority: .visible, usesDiskCache: false)
        }
        try? await Task.sleep(for: .milliseconds(10))
        pipeline.cancelRequest(
            for: cancelledURL,
            maxPixelSize: 2_048,
            usesDiskCache: false
        )

        _ = await blocker.value
        #expect(await visible.value == nil)
        #expect(!decodedURLs.withLock { $0.contains(cancelledURL) })
    }

    @Test func prefetchCancellationDoesNotCancelVisibleReplacement() async {
        let decodeCount = OSAllocatedUnfairLock(initialState: 0)
        let pipeline = ThumbnailRequestPipeline { _, _ in
            decodeCount.withLock { $0 += 1 }
            Thread.sleep(forTimeInterval: 0.04)
            return NSImage(size: NSSize(width: 12, height: 12))
        }
        let url = URL(fileURLWithPath: "/tmp/pipeline-visible-\(UUID().uuidString).jpg")

        let speculative = Task {
            await pipeline.image(for: url, maxPixelSize: 256, priority: .prefetch)
        }
        try? await Task.sleep(for: .milliseconds(5))
        let visible = Task {
            await pipeline.image(for: url, maxPixelSize: 256, priority: .visible)
        }
        try? await Task.sleep(for: .milliseconds(5))
        pipeline.cancelSpeculativeRequest(for: url, maxPixelSize: 256)

        #expect(await visible.value != nil)
        _ = await speculative.value
        #expect(decodeCount.withLock { $0 } >= 1)
    }

    @Test func visibleDecodeRunsBeforeQueuedPrefetches() async {
        let order = OSAllocatedUnfairLock(initialState: [String]())
        let pipeline = ThumbnailRequestPipeline(
            decode: { url, _ in
                order.withLock { $0.append(url.lastPathComponent) }
                Thread.sleep(forTimeInterval: 0.04)
                return NSImage(size: NSSize(width: 12, height: 12))
            },
            maximumConcurrentDecodes: 1
        )
        let unique = UUID().uuidString
        let blockerURL = URL(fileURLWithPath: "/tmp/0-blocker-\(unique).jpg")
        let prefetchURLs = (1...3).map {
            URL(fileURLWithPath: "/tmp/\($0)-prefetch-\(unique).jpg")
        }
        let visibleURL = URL(fileURLWithPath: "/tmp/4-visible-\(unique).jpg")

        let blocker = Task {
            await pipeline.image(for: blockerURL, maxPixelSize: 256, priority: .visible)
        }
        try? await Task.sleep(for: .milliseconds(5))
        let prefetches = prefetchURLs.map { url in
            Task { await pipeline.image(for: url, maxPixelSize: 256, priority: .prefetch) }
        }
        try? await Task.sleep(for: .milliseconds(5))
        let visible = Task {
            await pipeline.image(for: visibleURL, maxPixelSize: 256, priority: .visible)
        }

        _ = await blocker.value
        _ = await visible.value
        for prefetch in prefetches { _ = await prefetch.value }
        let decodedOrder = order.withLock { $0 }
        #expect(decodedOrder.first == blockerURL.lastPathComponent)
        #expect(decodedOrder.dropFirst().first == visibleURL.lastPathComponent)
    }

    @Test func defaultPipelineReservesTwoSlotsForVisibleWork() async {
        let started = OSAllocatedUnfairLock(initialState: [URL]())
        let release = DispatchSemaphore(value: 0)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let pipeline = ThumbnailRequestPipeline(decode: { url, _ in
            started.withLock { $0.append(url) }
            #expect(release.wait(timeout: .now() + 5) == .success)
            return nil
        })
        func request(_ name: String, _ priority: ThumbnailRequestPriority) -> Task<NSImage?, Never> {
            Task {
                await pipeline.image(for: root.appendingPathComponent(name), maxPixelSize: 512,
                                     priority: priority, usesDiskCache: false)
            }
        }
        func waitForCount(_ count: Int) async {
            let deadline = ContinuousClock.now + .seconds(2)
            while started.withLock({ $0.count }) < count && ContinuousClock.now < deadline {
                try? await Task.sleep(for: .milliseconds(5))
            }
            #expect(started.withLock { $0.count } == count)
        }
        var tasks = (0..<5).map { request("speculative-\($0)", .prefetch) }
        await waitForCount(2)
        tasks.append(request("visible-a", .visible))
        tasks.append(request("visible-b", .visible))
        await waitForCount(4)
        let names = started.withLock { $0.map(\.lastPathComponent) }
        #expect(Set(names.suffix(2)) == Set(["visible-a", "visible-b"]))
        for _ in tasks { release.signal() }
        for task in tasks { _ = await task.value }
    }

    @Test func speculativeDecodesLeaveCapacityForANewlyVisiblePhoto() async {
        let unique = UUID().uuidString
        let firstPrefetch = URL(fileURLWithPath: "/tmp/1-prefetch-\(unique).jpg")
        let secondPrefetch = URL(fileURLWithPath: "/tmp/2-prefetch-\(unique).jpg")
        let visibleURL = URL(fileURLWithPath: "/tmp/3-visible-\(unique).jpg")

        // Hold the first decode until the visible request starts. A fixed
        // sleep cannot guarantee that either task has run on a busy host.
        let started = OSAllocatedUnfairLock(initialState: [URL]())
        let releaseFirst = DispatchSemaphore(value: 0)
        let pipeline = ThumbnailRequestPipeline(
            decode: { url, _ in
                let first = started.withLock { order in
                    order.append(url)
                    return order.count == 1
                }
                if first {
                    #expect(releaseFirst.wait(timeout: .now() + 5) == .success)
                }
                return NSImage(size: NSSize(width: 12, height: 12))
            },
            maximumConcurrentDecodes: 2
        )
        func waitForStart(_ url: URL? = nil) async {
            let deadline = ContinuousClock.now + .seconds(2)
            while ContinuousClock.now < deadline {
                if started.withLock({ order in url.map { order.contains($0) } ?? !order.isEmpty }) { return }
                try? await Task.sleep(for: .milliseconds(5))
            }
            Issue.record("Timed out waiting for thumbnail decode")
        }
        let prefetches = [firstPrefetch, secondPrefetch].map { url in
            Task { await pipeline.image(for: url, maxPixelSize: 256, priority: .prefetch, usesDiskCache: false) }
        }
        await waitForStart()
        #expect(started.withLock { $0.count } == 1)
        let visible = Task {
            await pipeline.image(for: visibleURL, maxPixelSize: 256, priority: .visible, usesDiskCache: false)
        }
        await waitForStart(visibleURL)
        releaseFirst.signal()
        _ = await visible.value
        for prefetch in prefetches { _ = await prefetch.value }
        let order = started.withLock { $0 }
        #expect(order.count == 3)
        #expect(order.dropFirst().first == visibleURL)
        #expect(Set(order) == Set([firstPrefetch, secondPrefetch, visibleURL]))
    }
}
