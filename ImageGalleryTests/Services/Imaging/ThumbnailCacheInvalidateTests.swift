//
//  ThumbnailCacheInvalidateTests.swift
//  ImageGalleryTests
//
//  2026-07-05 (bug fix): 验证 ThumbnailCache.invalidate(url:) 清掉所有 set 过的 size
//    之前: hardcoded `[170, 200, 400, 1000, 2000, 4000]` 列表, 漏掉动态 size
//    (cell/hover/warmup). 旋转后 cell 缩略图保留旧方向直到 NSCache LRU evict
//    现在: 按 url 索引记录 set 过的 size, invalidate 清索引 + 清 NSCache
//
//  测试覆盖:
//    - 单一 size: set + invalidate 后 get miss
//    - 动态 size (cell/hover/warmup): set 多个 size, invalidate 后全部 get miss
//    - invalidate 未 set 过的 url: 0 crash, 0 副作用
//    - invalidate 后再 set 同样 url: 新 cache 命中 (索引不残留)
//

import Testing
import Foundation
import AppKit
@testable import ImageGallery

@Suite(.serialized)
struct ThumbnailCacheInvalidateTests {

    // 极简 1x1 NSImage 作 set 内容 (不需要真图片, 缓存 key 命中即可)
    private func makeStubImage() -> NSImage {
        return NSImage(size: NSSize(width: 1, height: 1))
    }

    @Test func invalidateClearsSingleSize() {
        let cache = ThumbnailCache(observesMemoryPressure: false)
        let url = URL(fileURLWithPath: "/tmp/test_invalidate_single_\(UUID().uuidString).jpg")
        let size: CGFloat = 200

        cache.set(makeStubImage(), url: url, maxPixelSize: size)
        #expect(cache.get(url: url, maxPixelSize: size) != nil)

        cache.invalidate(url: url)
        #expect(cache.get(url: url, maxPixelSize: size) == nil, "invalidate 后 get 应 miss")
    }

    @Test func invalidateClearsAllDynamicSizes() {
        // 2026-07-05 (bug fix): 模拟实际 cell/hover/warmup 用的动态 size
        //   之前 hardcoded list 漏掉这些 size, invalidate 后还能 get 到
        let cache = ThumbnailCache(observesMemoryPressure: false)
        let url = URL(fileURLWithPath: "/tmp/test_invalidate_dynamic_\(UUID().uuidString).jpg")
        let dynamicSizes: [CGFloat] = [
            80, 100, 400,                      // small section thumbnail / List / Timeline
            102, 204, 410,                     // startup warmup (cacheQuality * 0.4)
            384, 768, 1536,                    // cell initial (cacheQuality * 1.5)
            1024, 2000, 2048, 4000, 4096       // cell hover + immersive 大图
        ]

        // 1×1 测试图按 4 字节计费，确保测试覆盖所有尺寸的失效，不提前触发容量淘汰。
        for size in dynamicSizes {
            cache.set(makeStubImage(), url: url, maxPixelSize: size, cost: 4)
        }
        // 先确认全部命中
        for size in dynamicSizes {
            #expect(cache.get(url: url, maxPixelSize: size) != nil, "set 后应命中 size=\(Int(size))")
        }

        cache.invalidate(url: url)

        // 关键断言: 所有 size (含 hardcoded list 之外的) 都应 miss
        for size in dynamicSizes {
            #expect(
                cache.get(url: url, maxPixelSize: size) == nil,
                "invalidate 后 size=\(Int(size)) 应 miss — 之前 hardcoded 列表漏掉此 size"
            )
        }
    }

    @Test func invalidateUnsetURLIsNoop() {
        let cache = ThumbnailCache(observesMemoryPressure: false)
        let url = URL(fileURLWithPath: "/tmp/test_invalidate_unset_\(UUID().uuidString).jpg")
        // 没 set 过, invalidate 应 0 crash 0 副作用
        cache.invalidate(url: url)
        #expect(cache.get(url: url, maxPixelSize: 200) == nil)
    }

    @Test func invalidateThenSetWorks() {
        // 索引不能残留旧 size, 否则 set 同样 url 同样 size 时索引 Set 不变
        // (实质上是幂等, 测的是 invalidate 清索引 + set 重建索引的循环)
        let cache = ThumbnailCache(observesMemoryPressure: false)
        let url = URL(fileURLWithPath: "/tmp/test_invalidate_then_set_\(UUID().uuidString).jpg")
        let size: CGFloat = 256

        cache.set(makeStubImage(), url: url, maxPixelSize: size)
        cache.invalidate(url: url)
        cache.set(makeStubImage(), url: url, maxPixelSize: size)
        #expect(cache.get(url: url, maxPixelSize: size) != nil, "invalidate 后再 set 应重新缓存")
        cache.invalidate(url: url)
        #expect(cache.get(url: url, maxPixelSize: size) == nil, "二次 invalidate 仍应清")
    }

    @Test func invalidateOnlyAffectsTargetURL() {
        // invalidate 1 个 url 不应影响其他 url 的缓存
        let cache = ThumbnailCache(observesMemoryPressure: false)
        let targetURL = URL(fileURLWithPath: "/tmp/test_target_\(UUID().uuidString).jpg")
        let otherURL = URL(fileURLWithPath: "/tmp/test_other_\(UUID().uuidString).jpg")
        let size: CGFloat = 200

        cache.set(makeStubImage(), url: targetURL, maxPixelSize: size)
        cache.set(makeStubImage(), url: otherURL, maxPixelSize: size)

        cache.invalidate(url: targetURL)

        #expect(cache.get(url: targetURL, maxPixelSize: size) == nil, "target 应清")
        #expect(cache.get(url: otherURL, maxPixelSize: size) != nil, "其他 url 不受影响")

        // cleanup
        cache.invalidate(url: otherURL)
    }
}
