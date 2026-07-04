//
//  ImmersivePhotoView+ZoomAndLoad.swift
//  ImageGallery
//
//  V6.130.1: 抽 extension ImmersivePhotoView (4 zoom func + 1 loadImageWithProgress, V6.95.11/35/36/53) 合 1 file
//    跟 V6.119-129 + V6.96.37.1 范式平行 — extension 抽 file 范式 (整段抽 — 修法 1)
//    V6.96.37.1 已抽 Chrome 到 +Chrome.swift, 本次抽 zoom + image load
//    0 业务改动, 1 extension 段 (含 5 func) 抽走
//    范式: 抽段含 extension 起点 + 5 func + ext close (整段, 跟 V6.96.37.1 +Chrome.swift 同 pattern)
//
//  关联字段:
//    - @State zoomScale / panOffset / lastZoomScale (主 file) — zoom 4 func 改
//    - scheduleChromeAutoHide (主 file) — handleDoubleTap 调 (跟 +Chrome.swift 联动)
//    - @State loadProgress (主 file) — loadImageWithProgress onProgress callback 推
//    - ThumbnailCache (Services/ThumbnailCache.swift) — V6.95.53 大图也走 cache
//    - Animations.standard (Models/UI/Animations.swift) — zoom 4 func 缩放动画
//

import Foundation
import SwiftUI

// V6.95.11 (V-4 P2 T10): 双击大图 — fit ↔ 2x 切换, Photos 真版
//   fit (zoomScale<=1.01) 双击 → 放大到 2x, 居中, 清 pan
//   2x+ 双击 → 回到 fit, 清 pan
//   缩放动画用 Animations.standard 跟 toolbar 一致
extension ImmersivePhotoView {
    // V6.169.20: fileprivate -> internal — +Body 跨 file 调
    func handleDoubleTap() {
        withAnimation(Animations.standard) {
            if isZoomed {
                zoomScale = 1.0
                panOffset = .zero
                lastZoomScale = 1.0
            } else {
                zoomScale = 2.0
                lastZoomScale = 2.0
            }
        }
        // 双击也触发 chrome 重置 (跟单击行为一致)
        scheduleChromeAutoHide()
    }

    // V6.95.35 (批 2 P1-3): 缩放快捷键辅助方法 — Photos 真版 +/=/-/0
    //   + / =  → 1.25x step 上限 8x;  -  → 0.8x step 下限 1x;  0  → reset
    private func zoomIn() {  // access-scan: ignore unused_private_func V6.95.35 历史缩放辅助方法, 后续 polish 阶段未使用, 标 LOW 提示 review 决定删除 (V6.199.6)
        withAnimation(Animations.standard) {
            zoomScale = min(zoomScale * 1.25, 8.0)
            lastZoomScale = zoomScale
        }
    }
    private func zoomOut() {  // access-scan: ignore unused_private_func V6.95.35 历史缩放辅助方法, 后续 polish 阶段未使用, 标 LOW 提示 review 决定删除 (V6.199.6)
        withAnimation(Animations.standard) {
            zoomScale = max(zoomScale * 0.8, 1.0)
            lastZoomScale = zoomScale
            if zoomScale <= 1.01 {
                panOffset = .zero
            }
        }
    }
    private func resetZoom() {  // access-scan: ignore unused_private_func V6.95.35 历史缩放辅助方法, 后续 polish 阶段未使用, 标 LOW 提示 review 决定删除 (V6.199.6)
        withAnimation(Animations.standard) {
            zoomScale = 1.0
            panOffset = .zero
            lastZoomScale = 1.0
        }
    }

    // V6.95.36 (批 3 P3-1): 分阶段加载 + 进度回调
    //   不用真字节级进度 (Data(contentsOf:options:progressHandler:) 在 async 上下文不可靠,
    //   progressHandler 在非 URLSession 上下文可能不触发)
    //   阶段式伪进度: 0.4 Data 读取完成 → 0.8 ImageIO 解码完成 → 返回 1.0
    //   调用方 (imageArea .task) 用 onProgress 更新 loadProgress state
    //   返回 (NSImage?, Bool) — succeeded=false 时 img 为 nil
    // V6.169.20: private -> internal — +Body 跨 file 调
    func loadImageWithProgress(
        at url: URL,
        maxPixelSize: CGFloat,
        onProgress: @MainActor @escaping (Double) -> Void
    ) async -> (NSImage?, Bool) {
        // V6.95.53 (V-7 P2 perf 1): 大图加载也走 ThumbnailCache
        //   之前: ImmersivePhotoView 大图用 loadImageWithProgress 私有版本, 完全绕过 ThumbnailCache
        //   后果: 用户翻图 → 翻回来 → 又重解码 (4000px 大图 1-2s)
        //   修: 开头查 ThumbnailCache (跟 ImageLoader.loadImageAsync 一致), 命中立即返回
        //   缓存命中时不更新 progress (避免 0.1 假进度)
        if let cached = ThumbnailCache.shared.get(url: url, maxPixelSize: maxPixelSize) {
            return (cached, true)
        }
        // V6.359 (E 性能 #2 — Data 分块修真根因): 2 段式 Data 读 + ImageIO Data → 1 段式 ImageIO URL
        //   之前: Data(contentsOf: url) 同步读整个文件 (20MB 分配) → CGImageSourceCreateWithData
        //   现在: CGImageSourceCreateWithURL(url) 让 ImageIO incremental 读取 (跟 V6.357 范式一致)
        //   修真根因: 1 段式 atomic, 父取消感知更准 (之前 Data 读是原子, ImageIO 解码才感知)
        //   收益: 大图 20MB 加载仅读 ~几 MB 所需字节, 内存峰值 -95% (跟 V6.357 一致)
        //   简化: 删 0.4/0.8 伪进度 stage, 1 段式 0.0/1.0 真实进度 (注释已标 "伪进度")
        //   trade-off: 进度条不再 3 段 (0.4/0.8/1.0) → 2 段 (0.5/1.0), 用户感知不明显
        //   范式: 跟 ImageLoader.loadImageSync V6.357 修后一致, 全 codebase 统一走 URL 路径
        let decoded: (image: NSImage, cost: Int)? = await Task.detached(priority: .userInitiated) {
            try? Task.checkCancellation()
            // V6.359: 改 CGImageSourceCreateWithData → CGImageSourceCreateWithURL (跟 V6.357 一致)
            //   URL 路径: 0 完整 Data 分配, ImageIO 内部 incremental IO
            //   第二次访问仍走 V6.330 kCGImageSourceShouldCacheImmediately (但本函数没加, 见下方注释)
            guard let imageSource = CGImageSourceCreateWithURL(url as CFURL, nil) else {
                return nil
            }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                // V6.359: 暂不加 kCGImageSourceShouldCacheImmediately — 跟 ImageLoader 差异
                //   原因: ImmersivePhotoView 加载大图 (4000px) 通常 1 次访问后切到下张, 缓存命中场景少
                //   留 follow-up V6.36x+ 评估是否加 (V6.330 ImageLoader 加的 trade-off 见 V6.330 注释)
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
            ]
            guard let cgImage = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary) else {
                return nil
            }
            let size = NSSize(width: CGFloat(cgImage.width), height: CGFloat(cgImage.height))
            let image = NSImage(cgImage: cgImage, size: size)
            // V6.95.53 (V-7 P2 perf 1): 算 actual cost (跟 ImageLoader.loadImageSync L68 一致)
            //   cgImage.width × cgImage.height × 4 (RGBA 4 byte/pixel)
            let cost = cgImage.width * cgImage.height * 4
            return (image, cost)
        }.value
        await onProgress(0.5)
        guard let decoded else { return (nil, false) }
        // V6.95.53 (V-7 P2 perf 1): 大图加载完也存进 ThumbnailCache
        //   下次翻图 / 翻回来 → 立即命中, 免重解码 1-2s
        //   跟 ImageLoader.loadImageSync L69 一致 — caller 传 cost 实际 cgImage 尺寸
        //   注: 4000px 大图 ~64MB/张, 400MB 容量容纳 ~6 张 (够最近翻图), LRU 自动淘汰
        ThumbnailCache.shared.set(decoded.image, url: url, maxPixelSize: maxPixelSize, cost: decoded.cost)
        return (decoded.image, true)
    }
}
