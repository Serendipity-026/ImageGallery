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
        // 阶段 1: Data 读取 (主线程外)
        // 2026-06-29 fix (logic bug 5): 内部 detached 加 checkCancellation — 父取消感知
        //   之前: detached 不关联父 .task, 父取消时子仍跑完 (CPU/IO 浪费)
        //   现在: try? Task.checkCancellation() — 父取消时立即抛 CancellationError 退出
        //   限制: Data(contentsOf:) 同步 IO 是原子操作, 可能 cancel 标志还没检查就已完成
        //   但 onProgress / onLoadedImage 都不会执行, 浪费大幅减少
        let data: Data? = await Task.detached(priority: .userInitiated) {
            try? Task.checkCancellation()
            return try? Data(contentsOf: url)
        }.value
        await onProgress(0.4)
        guard let data, !data.isEmpty else { return (nil, false) }

        // 阶段 2: ImageIO 解码 (主线程外) — 返回 (NSImage, cost) 用来存 ThumbnailCache
        let decoded: (image: NSImage, cost: Int)? = await Task.detached(priority: .userInitiated) {
            // 2026-06-29 fix (logic bug 5): 同样加 checkCancellation
            try? Task.checkCancellation()
            // 用 ImageIO 走 thumbnail 路径, 跟 ImageLoader.loadImageSync 一致
            guard let imageSource = CGImageSourceCreateWithData(data as CFData, nil) else {
                return nil
            }
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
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
        await onProgress(0.8)
        guard let decoded else { return (nil, false) }
        // V6.95.53 (V-7 P2 perf 1): 大图加载完也存进 ThumbnailCache
        //   下次翻图 / 翻回来 → 立即命中, 免重解码 1-2s
        //   跟 ImageLoader.loadImageSync L69 一致 — caller 传 cost 实际 cgImage 尺寸
        //   注: 4000px 大图 ~64MB/张, 400MB 容量容纳 ~6 张 (够最近翻图), LRU 自动淘汰
        ThumbnailCache.shared.set(decoded.image, url: url, maxPixelSize: maxPixelSize, cost: decoded.cost)
        return (decoded.image, true)
    }
}
