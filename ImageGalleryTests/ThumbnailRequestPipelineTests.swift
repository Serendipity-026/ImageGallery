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
}
