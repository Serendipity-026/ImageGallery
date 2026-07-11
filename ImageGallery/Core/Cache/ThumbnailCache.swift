//
//  ThumbnailCache.swift
//  ImageGallery
//
//  缩略图内存缓存。避免重复解码。
//  缓存策略：NSCache + 内存限制（400MB）+ 自动淘汰。
//
//  V6.35.2: 加 countLimit (1500 项) + 缓存统计 (hit/miss/evict)
//    - 400MB byte cap 自动 LRU 跟 count limit 互补: byte 控制总内存, count 控制 entry 数
//    - 大库 (1万+ 照片) 多 size 缓存可能 5× 重复 (5 sizes/url), 1500 项约 ~300 张 url 全 size 覆盖
//
//  2026-07-05 (bug fix): invalidate(url:) 改用 size index 记录已 set 过的 size
//    之前: hardcoded `[170, 200, 400, 1000, 2000, 4000]` 列表, 漏掉动态 size:
//      - ThumbnailCacheQuality.pixelSize * 0.4 (startup warmup: 102/204/410)
//      - ThumbnailCacheQuality.pixelSize * 1.5 (cell initial: 384/768/1536)
//      - ThumbnailCacheQuality.pixelSize * 4   (cell hover: 1024/2048/4096)
//      - small section thumbnails 80 / ViewMode+List 100 / ViewMode+TimelineThumbnail 400
//    后果: 旋转 / 编辑后, cell 缩略图 / 大图 / 小型段头缩略图 保留旧方向 (用户看到错位图),
//          一直保留到 NSCache 因 LRU/容量自动 evict — 期间所有 cell 重渲都拿到脏图
//    修法: 维护 `urlSizes: [URL: Set<Int>]` 索引, set 时记录, invalidate 时按索引清
//    线程安全: OSAllocatedUnfairLock 包裹 (跟 statsLock 同范式, V6.58 P1.10)
//    内存成本: 5k url × ~32 byte + 25k size × ~4 byte ≈ 260KB
//              跟 400MB 缩略图 cache 相比 < 0.1%, 性价比高
//

import Foundation
import AppKit
import os

nonisolated final class ThumbnailCache: @unchecked Sendable {
    static let shared = ThumbnailCache()

    private let cache = NSCache<NSString, NSImage>()

    // V6.58 (audit P1.10): 改 OSAllocatedUnfairLock 包 counters
    //   之前 plain `var Int` 注释说 "atomic counter 跨线程安全" 实际不是原子 (read+write 3 ops)
    //   UI 主线程读 + Task.detached ImageLoader 写 → torn snapshots, hitRate 超出 [0,1], ThreadSanitizer 触发
    //   现在 lock 包裹所有 counter access, 原子化
    private struct Stats: Sendable {
        var hits: Int = 0
        var misses: Int = 0
        var evicts: Int = 0
    }
    private let statsLock = OSAllocatedUnfairLock<Stats>(initialState: Stats())

    // 2026-07-05 (bug fix): url → 已 set 过的 sizes 索引
    //   set() 记录; invalidate(url:) 按索引清 (替代 hardcoded size list)
    //   lock 包裹: 主线程 get/set (SwiftUI view) + background set (ImageLoader Task.detached) 并发
    //   key 用 Int 不用 CGFloat: 避免浮点 == 比较微妙不一致, makeKey 端也是 Int(maxPixelSize)
    private let sizeIndexLock = OSAllocatedUnfairLock<[URL: Set<Int>]>(initialState: [:])

    private init() {
        // V5.17: 200→400MB——600→1200px 后单图 ~5.76MB (1200²×4)
        //   200MB 仅能容纳 ~35 张；400MB 容纳 ~70 张（与 macOS Finder/Photos 类似）
        cache.totalCostLimit = 400 * 1024 * 1024
        // V6.35.2: countLimit 1500 — 防止 1万+ 照片库 hash entries 太多
        //   NSCache 用 dictionary 存, 1万 entry 也有内存压力 (每个 entry 几十 byte 字典开销)
        //   1500 = ~300 张 url × 5 sizes 覆盖, 跟 macOS Photos 类似
        cache.countLimit = 1500
    }

    // MARK: - 公共方法

    /// 获取缓存的图片 (V6.35.2: 加 hit/miss 统计)
    func get(url: URL, maxPixelSize: CGFloat) -> NSImage? {
        let key = makeKey(url: url, maxPixelSize: maxPixelSize)
        if let image = cache.object(forKey: key) {
            statsLock.withLock { $0.hits += 1 }
            return image
        }
        statsLock.withLock { $0.misses += 1 }
        return nil
    }

    /// 存储图片到缓存
    /// V5.32: 加 cost 参数 (默认 nil)——caller 传实际 cgImage 尺寸
    ///   - 之前用 maxPixelSize² × 4 估算, 偏大 3-4x
    ///   - NSCache evict 偏激进, LRU 命中率虚低
    ///   - 现在 caller 传实际 cost, 400MB 真正容纳 280 张
    /// 2026-07-05: 同步记录 size 到索引, invalidate(url:) 按索引清
    func set(_ image: NSImage, url: URL, maxPixelSize: CGFloat, cost: Int? = nil) {
        let key = makeKey(url: url, maxPixelSize: maxPixelSize)
        // V3.6.5 修正: image.size 是 points (不是 pixels)
        // V5.32: caller 传 cost, 缺省 fallback 到估算 (向后兼容)
        let actualCost = cost ?? Int(maxPixelSize * maxPixelSize * 4)
        cache.setObject(image, forKey: key, cost: actualCost)
        let sizeInt = Int(maxPixelSize)
        sizeIndexLock.withLock { index in
            var sizes = index[url] ?? []
            sizes.insert(sizeInt)
            index[url] = sizes
        }
    }

    /// V6.22.1 (P2 #2): invalidate 单张 URL 的所有缓存 (所有 maxPixelSize)
    ///   旋转 / 编辑后 thumbnail 方向变了, 必须清除
    /// 2026-07-05 (bug fix): 改用 size 索引 (按 url 记录 set 过的 size), 替代 hardcoded list
    ///   旧 hardcoded `[170, 200, 400, 1000, 2000, 4000]` 漏掉动态 size (cell/hover/warmup),
    ///   旋转后 cell 缩略图保留旧方向直到 NSCache LRU evict
    func invalidate(url: URL) {
        // 2026-07-05: 从 size 索引读 url 已 cache 的 sizes, 清 NSCache + 清索引
        //   withLock 内拷 Set 出来 — 后续 cache.removeObject 不需要持 sizeIndexLock
        let sizes = sizeIndexLock.withLock { index -> Set<Int> in
            let result = index[url] ?? []
            index[url] = nil
            return result
        }
        // V6.166.34 (P0 Swift 6 capture 修复, 2026-07-07): 删 var evictCount, 改 sizes.count
        //   之前: var evictCount = 0 + for 循环内 evictCount += 1
        //         Swift 6 严格模式: "Reference to captured var 'evictCount' in concurrently-executing code"
        //         (invalidate 整个 func 跑在 @MainActor, 但 sizeIndexLock.withLock closure 跨 actor)
        //   修: sizes 是 Set, count 直接拿, 不需要 var + loop
        for size in sizes {
            cache.removeObject(forKey: makeKey(url: url, maxPixelSize: CGFloat(size)))
        }
        DiskThumbnailCache.shared.invalidate(sourceURL: url)
        // V6.35.2: 主动删的也算 evict 统计 (现在 lock 原子)
        statsLock.withLock { $0.evicts += sizes.count }
    }

    // MARK: - 批量工具 (V6.P5.2 Phase 5 cache 打磨, 2026-07-07)

    /// 清空整个缓存 — 用户主动设 false (例如导入完成后, 重新载入时统一清理)
    ///   范式: macOS 真版 cache 通常给 "Reset cache" 设置项, 跟用户偏好挂钩
    ///   行为: NSCache.removeAll() + 清 urlSizes 索引; 不重置 stats (累计统计保留)
    ///   0 业务改动: 静态方法, 主动调用才会清
    func clearAll() {
        cache.removeAllObjects()
        sizeIndexLock.withLock { $0.removeAll() }
        DiskThumbnailCache.shared.clear()
    }

    /// 命中率 (0.0 - 1.0) — 累计 hit / (hit + miss), miss==0 时返 1.0 (避免除零)
    ///   范式: 监控类工具, 未来可在 debug menu 显示 "Thumbnail cache hit rate 87%"
    ///   当前 V6.P5.2: 仅作为静态 getter 暴露, 没主动调用 — 留 V6.next 用
    static var hitRate: Double {
        let s = ThumbnailCache.shared.statsLock.withLock { $0 }
        let total = s.hits + s.misses
        return total > 0 ? Double(s.hits) / Double(total) : 1.0
    }

    // MARK: - 私有

    private func makeKey(url: URL, maxPixelSize: CGFloat) -> NSString {
        // key = "文件路径_最大像素"
        return "\(url.path)_\(Int(maxPixelSize))" as NSString
    }
}
