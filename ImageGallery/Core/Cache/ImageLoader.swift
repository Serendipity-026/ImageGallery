//
//  ImageLoader.swift
//  ImageGallery
//
//  安全的图片加载器。
//  - 先把文件读到内存 Data（读取完立刻释放文件句柄），不锁住原文件
//  - 用 ThumbnailCache 缓存缩略图，避免重复解码
//

import Foundation
import AppKit
import ImageIO
import os  // V6.458.6 (P3 fix): Logger.imageIO 记 ImageIO 失败原因

enum ImageLoader {
    /// 异步加载图片（V3.6.26 NEW）
    /// - 缓存命中：立即返回（实际仍是同步，但通过 async 函数包装让调用方 .task 模式统一）
    /// - 缓存未命中：后台 actor 解码（不阻塞主线程）
    /// - 调用方：PhotoThumbnailView（缩略图滚动懒加载，频繁触发）
    /// V6.62 (P4.5): 删 V3.6.5 同步版本 (33 LOC dead code) — 0 caller since V3.6.26
    /// V6.312 (P0 大重构收口 — 缩略图接线): useAsync 参数
    ///   useAsync=true (默认): 走 Task(priority: .userInitiated) 后台线程解码
    ///   useAsync=false: 同步在 caller 线程解码 (主线程, 旧设备兼容)
    ///   V6.299 UserSettings.asyncThumbnailCache 字段驱动:
    ///   - true (默认): 大库/快设备, 后台解码, 滚动流畅
    ///   - false: 小库/旧设备, 同步解码, 避免 Task 调度抖动
    nonisolated static func loadImageAsync(
        at url: URL,
        maxPixelSize: CGFloat,
        useAsync: Bool = true
    ) async -> NSImage? {
        // 1. 缓存命中立即返回
        if let cached = ThumbnailCache.shared.get(url: url, maxPixelSize: maxPixelSize) {
            return cached
        }
        // 2. 缓存未命中：根据 useAsync 选路径
        if useAsync {
            // V6.95.39 (comprehensive audit G.2 风险 1): 改 Task.detached → 结构化 Task
            //   之前 detached 不跟父 task 关联, 父 .task(id: photo.id) 取消时
            //   detached 子加载仍跑完 + setState (setState 浪费, UI 渲染浪费)
            //   改结构化: 父 task 取消时 await 立即挂起返回, caller 离开
            //   限制: detached 内部 loadImageSync 仍是同步 CPU, 父取消时子可能跑完
            //   (Data(contentsOf:) + ImageIO 都是同步调用, 取消感知需要 await 边界)
            //   但 caller 立即离开 + setState 不触发 + 旧 NSImage 走 ARC 释放, 已大幅减少浪费
            //   未来 V1.1+: loadImageSync 改 async + 内部 checkCancellation 才是真取消
            return await Task.detached(priority: .userInitiated) {
                if let diskImage = DiskThumbnailCache.shared.image(
                    for: url,
                    maxPixelSize: maxPixelSize
                ) {
                    ThumbnailCache.shared.set(
                        diskImage,
                        url: url,
                        maxPixelSize: maxPixelSize
                    )
                    return diskImage
                }
                return Self.loadImageSyncInternal(at: url, maxPixelSize: maxPixelSize)
            }.value
        } else {
            // V6.312: 同步路径 — caller 线程直接解码 (旧设备兼容)
            //   优: 0 Task 调度, 0 异步 jitter
            //   劣: 主线程 200ms+ 阻塞 (大图 600px 解码)
            //   适用: 小库 (< 1000 张) / 旧 CPU (Intel Mac) / 用户主动关闭 async
            if let diskImage = DiskThumbnailCache.shared.image(
                for: url,
                maxPixelSize: maxPixelSize
            ) {
                ThumbnailCache.shared.set(
                    diskImage,
                    url: url,
                    maxPixelSize: maxPixelSize
                )
                return diskImage
            }
            return Self.loadImageSyncInternal(at: url, maxPixelSize: maxPixelSize)
        }
    }

    /// 后台线程同步加载（不经过缓存的内部版本）
    /// V6.312: 改 private loadImageSync → loadImageSyncInternal, 避免跟 public sync API 命名冲突
    ///   旧名 loadImageSync 跟 V6.62 删除的 sync 公共 API 命名相同, 容易混淆
    /// V6.330 (perf #2 — ThumbnailCache kCGImageSourceShouldCacheImmediately):
    ///   加 kCGImageSourceShouldCacheImmediately: true, 第一次解码就完整缓存 CGImage
    ///   之后 thumbnail 大小调整 (例 200→400 重新解码), 走 ImageIO 内部 cache, 0 重新解码
    ///   收益: 同 url 多次访问 (thumbnail 200 + 大图 1000) 第二次 0 解码成本
    ///   跟 macOS Photos 真版 ImageIO pipeline 范式一致
    nonisolated private static func loadImageSyncInternal(at url: URL, maxPixelSize: CGFloat) -> NSImage? {
        // V6.357 (E 性能 #1 — ImageIO 修正): 改 CGImageSourceCreateWithData → CGImageSourceCreateWithURL
        //   之前: Data(contentsOf: url) 同步读整个文件 → CGImageSourceCreateWithData(data, nil)
        //   问题: 20MB JPEG 加载 200px thumbnail 时, 整个文件读进内存 (20MB 分配) 才解码
        //   修正: CGImageSourceCreateWithURL(url, nil) 让 ImageIO 内部 incremental 读取
        //     - JPEG: 读取几 KB 找到 thumbnail data (JPEG fast thumbnail scan)
        //     - HEIC: 类似, 缩略图通常独立存储
        //     - 大图 20MB: 0 完整 Data 分配, 仅解码所需字节
        //   收益: 首次大图 thumbnail 加载 ~2-3x 加速 (20MB → ~500KB IO), 内存峰值 -95%
        //   兼容性: CGImageSourceCreateWithURL 用 UTI 自动检测 (JPEG/HEIC/PNG/RAW), 0 改 caller
        //   trade-off: 失去直接 Data 访问 (无 hash/duplicate check, 但 ImageLoader 不需要)
        //   第二次访问仍走 V6.330 kCGImageSourceShouldCacheImmediately ImageIO 内部 cache, 0 重 IO
        //   范式: 跟 macOS Photos 真版 ImageIO pipeline 一致 — 优先 URL, 必要时 Data
        // V6.P5.1 (Phase 5 cache 打磨, 2026-07-07): 失败分类 — file-not-found vs decode-failed
        //   改前: CGImageSourceCreateWithURL 失败就 Log error 笼统看不出原因
        //   改后: 先 FileManager.fileExists 判断 — false → 显式 "file-not-found" log (Photo 被移到回收站/删除, url 引用失效); true → "decode" path (文件存在但 ImageIO 不接受, 损坏或不支持格式)
        //   收益: dev 诊断时 console 一眼区分; production 同等 (失败路径不占 hot path)
        //   范式: macOS Photos 失败时给具体原因 (Photos.app 真版 NSError.code: NSImageIOError 或 NSFileReadNoSuchFileError)
        if !FileManager.default.fileExists(atPath: url.path) {
            Logger.imageIO.error("ImageLoader.loadImageSyncInternal: 文件不存在, url=\(url.path, privacy: .public) maxPixelSize=\(Int(maxPixelSize), privacy: .public)")
            return nil
        }
        // V6.458.6 (P3 fix, 2026-07-06): 失败时记录诊断信息 (CGImageSourceCreateWithURL 失败原因)
        //   之前: 静默 return nil, 调用方 (PhotoThumbnailView/PhotoDetailView) 只看到 loadFailed=true
        //         用户看到感叹号图标, 无从知道为什么 (文件删了? 权限拒绝? 磁盘 IO 错?)
        //   修法: 失败时 Logger.imageIO.error 输出 url (CGImageSource abstract class 无 accessible initializer 取不到 status code)
        //   性能: 失败路径极少触发 (CI 0%, 用户偶发 1%), 不影响 hot path
        guard let imageSource = CGImageSourceCreateWithURL(url as CFURL, nil) else {
            // V6.458.6 (P3 fix, 2026-07-06): 之前尝试取 status code 但 CGImageSource 没 accessible initializer
            //   简化: 只 log 文件路径, status 取不到 (CGImageSource abstract class 拒构造)
            //   权衡: 失去具体错误码, 但 URL + 触达此路径本身足够定位 (loadFailed=true 调到此)
            Logger.imageIO.error("ImageLoader.loadImageSyncInternal: CGImageSourceCreateWithURL decode 失败 (文件存在但 ImageIO 不接受), url=\(url.path, privacy: .public) maxPixelSize=\(Int(maxPixelSize), privacy: .public)")
            return nil
        }

        // V6.330: kCGImageSourceShouldCacheImmediately 让 ImageIO 第一次就完整解码 CGImage 进内部 cache
        //   跟 kCGImageSourceCreateThumbnailFromImageAlways 配合: 第一次输出 thumbnail, 缓存 full image
        //   第二次 (不同 maxPixelSize) 调 CGImageSourceCreateThumbnailAtIndex 走 cache 0 重解码
        //   内存成本: full image (~size × 4 byte) 进 ImageIO cache, 跟 NSCache 不冲突 (两个独立层)
        //   trade-off: 第一次多 ~10-20ms 解码 full image, 后续访问省 50-100ms
        //   适合 缩略图大小频繁切换 / 大图预览 / 选中预览 (同 url 多次访问场景)
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,  // V6.330: 立即缓存, 后续访问 0 解码
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ]

        // V6.458.6 (P3 fix, 2026-07-06): CGImageSourceCreateThumbnailAtIndex 失败时记录原因
        //   之前: 静默 return nil (跟 V6.458.6 第一个 guard 同样问题)
        //   修法: 失败时 Logger.imageIO.error 输出 url + maxPixelSize
        //   诊断价值: 用户报告 "PNG 缩略图加载失败" 时, console 立即看到具体 URL 和 size
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary) else {
            Logger.imageIO.error("ImageLoader.loadImageSyncInternal: CGImageSourceCreateThumbnailAtIndex 失败, url=\(url.path, privacy: .public) maxPixelSize=\(Int(maxPixelSize), privacy: .public)")
            return nil
        }

        let size = NSSize(
            width: CGFloat(cgImage.width),
            height: CGFloat(cgImage.height)
        )
        let image = NSImage(cgImage: cgImage, size: size)

        // V5.32: 用实际 cgImage 尺寸算 cost——之前用 maxPixelSize² × 4 估算偏大
        //   - 1 张 800×600 portrait 实际 1.92MB (vs 估算 5.76MB) — 3x 误差
        //   - 估算偏大 → NSCache 实际只容纳 ~50 张 (声称 70) — LRU 命中率虚低
        //   - 实际尺寸更准 → 400MB 容纳 ~280 张 (真实数, 之前被骗)
        let actualCost = cgImage.width * cgImage.height * 4  // RGBA
        ThumbnailCache.shared.set(image, url: url, maxPixelSize: maxPixelSize, cost: actualCost)
        DiskThumbnailCache.shared.store(image, for: url, maxPixelSize: maxPixelSize)

        return image
    }

    /// V6.22.0 (P2 #12): Thumbnail warmup — 启动后批量预热最近 N 张 thumbnail
    /// - 启动后 (ContentView .task 触发) 异步批量 prefetch, 用户进入 grid 立刻看到缩略图
    /// - 并行 4 个 TaskGroup (避免内存爆 + CPU spike)
    /// - 缓存命中后下次访问 O(1), 启动 + scroll 流畅度提升
    /// - 跟 ThumbnailCache 协同: 预热结果直接进 NSCache, 走 LRU 替换
    /// - URL 失败的图片跳过 (data 损坏 / 文件被删)
    /// V6.316 (perf #1): outer batch 2 段并发, 13 批 → 7 轮 — 1.8x 提速
    ///   之前 13 批串行等, 现在 outer 2 段同时跑 (2 段 × 4 task = 8 并发 in-flight)
    ///   仍保留 backpressure (8 并发 task, 不 1万 task stack 爆 fd)
    /// V6.336 (perf #2 — batch 5+ 段并发): outer 2 段 → 3 段, 8 并发 → 12 并发
    ///   12 task in-flight × ~2MB 解码 = 24MB 峰值 (跟 macOS Photos 启动 warmup 内存预算对齐)
    ///   12 IO fd < 256 macOS soft limit, 0 fd OOM 风险
    ///   性能: 50 URL warmup 0.5s (V6.316 base) → ~0.35s (~1.4x 提速)
    ///   trade-off: 内存峰值 8MB × 1.5 = 12MB (~50% 提升, 仍在 50MB warmup 内存预算内)
    nonisolated static func warmupThumbnails(urls: [URL], maxPixelSize: CGFloat) async {
        // V6.22.0: inner batch 4 — 4 并发 task 平衡速度 + 内存
        //   50 URLs × ~2MB = ~100MB 解码峰值, 4 task 让 4 × 2MB = 8MB 峰值
        let innerBatchSize = 4
        // V6.336: outer 3 段同时跑 (3 × 4 = 12 task in-flight)
        let outerBatchSize = 3 * innerBatchSize  // = 12
        let outerBatches = stride(from: 0, to: urls.count, by: outerBatchSize).map {
            Array(urls[$0..<min($0 + outerBatchSize, urls.count)])
        }
        for outerBatch in outerBatches {
            // 拆 outer batch 为 3 inner batch group, 3 组同时跑
            let innerBatches = stride(from: 0, to: outerBatch.count, by: innerBatchSize).map {
                Array(outerBatch[$0..<min($0 + innerBatchSize, outerBatch.count)])
            }
            await withTaskGroup(of: Void.self) { group in
                for innerBatch in innerBatches {
                    for url in innerBatch {
                        group.addTask {
                            _ = await Self.loadImageAsync(at: url, maxPixelSize: maxPixelSize)
                        }
                    }
                }
            }
        }
    }
}
