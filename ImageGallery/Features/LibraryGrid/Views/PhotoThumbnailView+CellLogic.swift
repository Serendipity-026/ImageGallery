//
//  PhotoThumbnailView+CellLogic.swift
//  ImageGallery
//
//  V6.137.2: 抽 PhotoCellContent 9 个 logic func/var (state helper + aspect + payload + dragCount)
//    到独立 file
//    跟 V6.127.3 +Body / V6.127.1 +Helpers / V6.127.2 +Types / V6.137.1 +CellView 范式一致
//    抽 1 段 helpers 段 (L158-L245, 88 行, 含 MARK + 9 func/var)
//    逻辑集中: 失败重试 + hover 预热 + daysLeft/badge + tooltip + a11y + selection state
//    + aspectRatio + drag payload + dragCount
//    0 业务改动, PhotoCellContent 公开 API 0 变化
//
//  关联字段:
//    - PhotoCellContent (主 file private struct) — 所有 func/var 仍属 PhotoCellContent
//    - PhotoStats (主 file) — daysLeft 调 daysUntilPurge
//    - ImageLoader (主 file) — retryLoad 调 loadImageAsync
//    - PhotoDragItem (主 file) — makeDragPayload 返回
//    - CellSelectionState (Views/Detail/PhotoThumbnailView+Types.swift, V6.127.2 抽) — selectionState 返回
//    - BadgeColor (Views/Detail/PhotoThumbnailView+Types.swift, V6.127.2 抽) — daysLeftBadgeColor 返回
//

import Foundation
import SwiftUI

// V6.237 A.14 hotfix: extension PhotoCellContent 包裹从原 L88 上提到 L20 之前
//   之前 retryLoad (L26-48) + scheduleHoverWarmup (L51-70) 在 file 顶层, PhotoCellContent 实例属性
//   (isRetrying / loadFailed / loadedImage / photo) 解析不到 → 报 'Cannot find X in scope'
//   根因: V6.137.2 抽 file 时 func 跟 doc comment 顺序错位, 后续某次 commit 把 extension 起点下移时把 2 个 func 甩到 extension 外
//   修法: extension 整个上提到 retryLoad doc comment 之前, L88 那个 extension 删掉
extension PhotoCellContent {
    // MARK: - retryLoad + scheduleHoverWarmup (V6.137.2 抽错位, V6.237 hotfix 修正)

    /// V6.95.16 (V-5 T6): 失败点击重试 — 复用 .task 里的 loadImageAsync 逻辑
    ///   isRetrying 防双击: 第一次触发后到 await 完成才允许下一次 (避免 race)
    ///   Photos 真版失败态: 点击 icon 即重试, 不需 dialog
    /// V6.176.2 (P1 polish): Task.checkCancellation() 取消感知 — 之前 Task 闭包强引用 self (struct copy)
    ///   cell 消失时旧 copy 还在闭包里, 修改旧 copy 写时复制浪费 (UI 不可见, 但 task 跑完才释放)
    ///   加 try Task.checkCancellation() 在 await 后 — SwiftUI 父 .task 取消 (photo.id 变 / cell 消失) 时
    ///   自动传递到子 Task (Task 结构相同), 立即 return 不继续改旧 copy
    ///   0 视觉改: 失败态 cell 消失后, 旧 task 立即结束, 不写旧 copy
    ///   0 业务改: 成功 / 失败路径行为一致, 仅减少无用 work
    func retryLoad() {  // V6.169.7: internal 跨 +CellView
        guard !isRetrying else { return }
        isRetrying = true
        loadFailed = false
        Task { @MainActor in
            // V6.176.2: await 前先 checkCancellation — 父 task 取消时立即 return
            if Task.isCancelled { isRetrying = false; return }
            // V6.314: maxPixelSize 改 settings.thumbnailCacheQuality 驱动
            //   cell initial = 1.5x quality.pixelSize (256*1.5=384 / 512*1.5=768 / 1024*1.5=1536)
            //   quality 跟 cell display 视觉一致: low→缩略图勉强够用, high→Retina 大屏清晰
            let cacheQuality = ThumbnailCacheQuality(rawValue: settings.thumbnailCacheQuality) ?? .medium
            let cellMaxPixelSize = CGFloat(cacheQuality.pixelSize) * 1.5
            let img = await ImageLoader.loadImageAsync(
                at: photo.fileURL,
                maxPixelSize: cellMaxPixelSize,
                // V6.312: 传 settings.asyncThumbnailCache — UserSettings 驱动
                useAsync: settings.asyncThumbnailCache
            )
            // V6.176.2: await 后再 checkCancellation — 期间父 task 取消 (cell 消失), 不写旧 copy
            if Task.isCancelled { isRetrying = false; return }
            if img == nil {
                loadFailed = true
            } else {
                loadedImage = img
            }
            isRetrying = false
        }
    }

    /// V6.95.18 (V-5 P2 T10): hover 0.3s 预热大图
    ///   - cell hover 0.3s 后调 ImageLoader.loadImageAsync(maxPixelSize: 2000)
    ///   - 比 thumbnail 600 大 3.3x, 介于 thumbnail 跟 immersive 4000 之间
    ///   - 进入 immersive 缓存命中, 0 等待; 拖出 preview / 滚动快时也享受
    ///   - debounce 0.3s: 鼠标划过不算, 真 hover 才预热
    ///   - 预热用 ThumbnailCache 缓存 (跟 thumbnail 共享 NSCache, 走 LRU)
    ///   - cancel 任务: photo.id 变化 / cell 消失 (Task 自动取消)
    /// V6.332 (perf #1 — 大图预读): 0.3s → 2 段 prewarm (0.2s medium + 0.5s big)
    ///   之前 0.3s 单一 debounce, 用户进 immersive 已 200ms 等待
    ///   0.2s 触发 medium 1024 px (介于 thumbnail 跟 immersive 中间档) — 滚动停 / 划过即预热
    ///   0.5s 触发 big 4x quality (跟 V6.314 一致, 1024*4=4096 / 2048 / 8192) — 真 hover 才预热
    ///   trade-off: 多 1 个 loadImageAsync (medium 1024), 但 1024 解码 ~10ms, ImageIO 内部 cache (V6.330)
    ///     后续 big 4x 走 cache 0 重解码, 0 浪费
    ///   0.2s 折中: 比 0.3s 早 100ms 启动, 比 0.1s 划过概率小
    ///   跟 macOS Photos 真版 hover 渐进预读范式一致
    func scheduleHoverWarmup() async {
        // V6.332: 0.2s 触发 medium 预热 (1024 px, 中间档)
        do {
            try await Task.sleep(nanoseconds: 200_000_000)  // 0.2s debounce — medium
        } catch {
            return  // task 被取消 (cell 消失 / photo 变化)
        }
        // V6.332: medium 1024 — 介于 cell initial (~768) 跟 big (4x) 之间, 早一步覆盖
        _ = await ImageLoader.loadImageAsync(
            at: photo.fileURL,
            maxPixelSize: 1024,
            useAsync: settings.asyncThumbnailCache
        )
        // V6.332: 0.5s 触发 big 4x 预热 (真 hover 大图预览)
        do {
            try await Task.sleep(nanoseconds: 300_000_000)  // 0.3s 后再 0.5s
        } catch {
            return
        }
        // V6.314: hover 预热 = 4x quality.pixelSize (1024*4=4096 / 2048 / 8192)
        //   比 cell initial (1.5x) 大, 介于 thumbnail 跟 immersive 之间
        let cacheQuality = ThumbnailCacheQuality(rawValue: settings.thumbnailCacheQuality) ?? .medium
        let hoverMaxPixelSize = CGFloat(cacheQuality.pixelSize) * 4
        _ = await ImageLoader.loadImageAsync(
            at: photo.fileURL,
            maxPixelSize: hoverMaxPixelSize,
            // V6.312: hover 预热也走 settings 驱动 — 用户关 async 时 hover 预热同步
            useAsync: settings.asyncThumbnailCache
        )
    }
//  段范围: L158-L245 (// MARK: - helpers 段, 88 行, 9 func/var)
//    9 func/var 列表:
//    - retryLoad (L95-111) — V6.95.16 (V-5 T6) 失败点击重试
//    - scheduleHoverWarmup (L120-131) — V6.96 hover 预热 (ThumbnailCache 共享)
//    - daysLeft (L161-163) — V3.6.6 距离永久删除天数
//    - daysLeftBadgeColor (L167-178) — V4.1.0 颜色编码 (红/橙/黄/灰)
//    - tooltipText (L181-190) — V3.6.10 hover tooltip
//    - photoA11yLabel (L195-203) — V6.95.53 (V-7 P3 a11y 5) VoiceOver 综合 label
//    - selectionState (L205-219) — 5 档 CellSelectionState
//    - aspectRatio (L221-226) — photo.width/height
//    - makeDragPayload (L230-237) — V6.95.51 删多选 count+fileURLs dead field
//    - dragCount (L240-245) — V3.7.2 多选 "共 N 张" badge
//

    /// V3.6.6: 距离永久删除的剩余天数
    var daysLeft: Int? {
        PhotoStats.daysUntilPurge(trashedAt: photo.trashedAt, retentionDays: retentionDays)
    }

    /// V4.1.0 NEW: 剩余天数 badge 颜色编码
    /// - ≤3 红 / 4-7 橙 / 8-14 黄 / >14 灰
    func daysLeftBadgeColor(days: Int) -> BadgeColor {
        if days <= 3 {
            return BadgeColor(foreground: .white, background: Palette.destructive)
        } else if days <= 7 {
            return BadgeColor(foreground: .white, background: Surface.warningOrange)
        } else if days <= 14 {
            return BadgeColor(foreground: .primary, background: Surface.favorite.opacity(0.85))
        } else {
            return BadgeColor(foreground: .primary,
                              background: Color(nsColor: .controlBackgroundColor).opacity(0.9))
        }
    }

    /// V3.6.10: hover tooltip
    var tooltipText: String {
        var parts: [String] = [photo.filename]
        if photo.width > 0 && photo.height > 0 {
            parts.append("\(photo.width) × \(photo.height)")
        }
        if photo.fileSize > 0 {
            parts.append(ByteCountFormatter.string(fromByteCount: photo.fileSize, countStyle: .file))
        }
        return parts.joined(separator: " · ")
    }

    // V6.95.53 (V-7 P3 a11y 5): cell a11y label — 综合 filename + rating + state
    //   VoiceOver 一次念完整个 cell (避免逐个 Image/Text/Badge 分开念)
    //   包含: 文件名 + 评分 (1-5 或 0=无) + 选中态 + 回收站态
    var photoA11yLabel: String {
        var parts: [String] = [photo.filename]
        if photo.rating > 0 {
            parts.append("评分 \(photo.rating) 星")
        }
        if isActive { parts.append("已选中") }
        if photo.isInTrash { parts.append("在回收站") }
        return parts.joined(separator: ", ")
    }

    var selectionState: CellSelectionState {  // V6.169.7: internal 跨 +CellView
        // V6.95.16.1 (V-5 P0 hotfix): selectionState 加 .focused 分支
        //   V6.95.15 加 CellSelectionState 5 档 (none/single/multi/focused/hover)
        //   但 selectionState 计算属性只返 3 档 → 漏 .focused
        //   优先级: focused > selected > hover (跟 V6.95.15 注释一致)
        //   .hover 永远不返: V-5 T1 hover 视觉原走独立 .overlay(RoundedRectangle.stroke),
        //     不走 cellSelectionOverlay, 避免两个 overlay 互相覆盖
        //     V6.95.16.11: hover border .overlay 撤回 (用户反馈框选卡片边缘), 但 .hover case 保留
        //       (enum 完整性 + 未来可能用 CellSelectionState 表达 hover 视觉)
        //   CellSelectionState.hover case 保留 (enum 完整性 + 未来整合用), 但 selectionState 不返
        if isFocused { return .focused }
        if isActive { return .single }
        if isInMultiSelect { return .multi }
        return .none
    }

    var aspectRatio: CGFloat {
        if photo.width > 0 && photo.height > 0 {
            return CGFloat(photo.width) / CGFloat(photo.height)
        }
        return 1.0
    }

    // V6.417 (bug fix, 2026-07-05): cellMaxPixelSize 显式标 internal 跨 file 可见
    //   V6.416 抽 func 时漏 access control (默认 internal 但未显式标)
    //   Body.swift 调 cellMaxPixelSize() 跨 +CellLogic extension, Xcode 26.6 strict
    //   报 "Cannot find 'cellMaxPixelSize' in scope" — 跟 V6.154 / V6.169.7 同根因
    //   修法: 显式 internal 强制跨 file 可见
    //   范式: 跟 V6.169.7 "private -> internal" 修 +CellView extension access 范式续
    internal func cellMaxPixelSize() -> CGFloat {
        let cacheQuality = ThumbnailCacheQuality(rawValue: settings.thumbnailCacheQuality) ?? .medium
        return CGFloat(cacheQuality.pixelSize) * 1.5
    }

    // V6.166.34.7: 删 @ViewBuilder — PhotoDragItem 不是 View, 是 NSItemProvider 子类
    //   @ViewBuilder 不允许 explicit return, 报 "Application of result builder 'ViewBuilder' disabled by explicit 'return'"
    //   修: 删 @ViewBuilder — func 返回非 View 类型 (PhotoDragItem), SwiftUI @ViewBuilder 不适用
    //   行为兼容: makeDragPayload 之前就只 return 1 个 expression, 删 builder 跟原行为等价
    func makeDragPayload() -> PhotoDragItem {
        // V6.95.51: 删多选分支的 count + fileURLs 字段 (P3 dead field, 0 reader)
        //   之前 V3.7.2 历史 bug: 多选时 fileURLs 传的是 [photo.fileURL] (单 cell URL), 不是 selectedURLs
        //     — 但字段本身 0 reader, bug 无影响, 现已删
        //   行为不变: 多选拖到 Finder 仍走 photo.fileURL (ProxyRepresentation 暴露单 fileURL)
        //   真 multi-file 需求 (整组 URL) 出现时, 走 NSItemProvider 扩 (V3.7.2 polish 计划)
        return PhotoDragItem(photoID: photo.id, fileURL: photo.fileURL)
    }

    /// V3.7.2: 多选时 preview 显示 "共 N 张"
    var dragCount: Int {  // V6.169.7: internal 跨 +CellView
        if selection.selectedIDs.contains(photo.id) {
            return selection.selectedIDs.count
        }
        return 1
    }
}
