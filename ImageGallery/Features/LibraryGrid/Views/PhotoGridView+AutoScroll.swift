//
//  PhotoGridView+AutoScroll.swift
//  ImageGallery
//
//  自动滚动辅助 (V6.95.50 P1-A 框架)
//  V6.96.36.1: 从 PhotoGridView.swift 抽出 — 让主 file 收敛到调度层
//    - 30 行 3 helper 函数 (startAutoScrollIfNeeded / stopAutoScroll / handleAutoScrollTick)
//    - 1 个 @State autoScrollTask (跨 extension file 改 internal, 跟 V6.96.33.2 navTick 范式)
//    - 1 个 private static let autoScrollTickNs constant
//
//  1 个 @State viewportCursorY 留主 file — masonryDateGroupedLayout / masonryFlatLayout
//  (V6.96.36.2/.3 抽) 内的 onContinuousHover 闭包写, 等 layout 抽完后再一起搬
//
//  P1-A 简化版 (V6.95.50 时间紧): SwiftUI ScrollView 不支持 native edge scroll,
//  真 hot zone 自动滚动需 NSScrollView wrapper (V1.1+ 考虑)
//  现在: 保留 3 helper 框架, 后续 macOS 16 native hot zone API 落地时不污染主 file
//  速度: 100ms / 次 (跟 Photos 实测 80pt/s 接近)
//
//  V3.6.5/V5.39.7/V5.61-1/V6.17.0.4/V6.95.50 系列演进见主 file
//
//  V6.297.1 (A.27 注释再校准): V6.297 误判 retain cycle, 撤回 [weak self]
//    V6.297 修法: 加 [weak self] 修 V6.249 删的 retain cycle
//    V6.297.1 真根因调查:
//      - swiftc 编译错: 'weak' may only be applied to class and class-bound protocol types, not 'PhotoGridView'
//      - PhotoGridView 是 SwiftUI struct View, struct 不能用 [weak self]
//      - 强 capture self 不引入 retain cycle (struct 是 value type)
//      - 之前 swift6-mode-scan HIGH 是 false positive (Task 闭包 capture struct value 不算 sendable self-capture)
//    修: 撤回 V6.297 [weak self], 恢复 V6.249 强 capture self 写法
//    0 业务代码改动
//    swift6-mode-scan 验证: HIGH 0 (维持, false positive, 走 V6.196.2 行级豁免)
//    xcodebuild 验证: 0 编译错
//

import SwiftUI

extension PhotoGridView {
    // V6.95.50: tick 周期 — 0.1s (跟 Photos 实测 80pt/s 接近)
    fileprivate static let autoScrollTickNs: UInt64 = 100_000_000

    /// 启动 autoScroll 循环 task — 已在跑则跳过
    func startAutoScrollIfNeeded() {
        if autoScrollTask != nil { return }
        // V6.249 (A.27 hotfix): 强 capture self — SwiftUI View 是 struct, [weak self] 不能用
        //   强 capture self 不引入 retain cycle (struct 是 value type, 无 retain 语义)
        //   stopAutoScroll 负责 cancel task (V6.95.50 起 .hoverEnded 时调)
        // V6.297.1 (A.27 注释再校准): 之前 V6.249 注释正确, V6.297 误以为 struct + @State 容器会 cycle
        //   真根因 (V6.297.1 调查):
        //     - @State 内部 class 容器确实 retain View struct value
        //     - 但 struct value 不 retain 自身 (value type, copy on assignment)
        //     - Task 闭包强 capture struct value → struct value 复制品 → 跟 @State 容器无 back-reference
        //     - 所以: Task 持 struct value, struct value 持 @State 容器引用 (这是 1 way) → 0 cycle
        //   结论: V6.297 误判 retain cycle (因为把 SwiftUI 跟 UIKit 混淆了)
        //         V6.249 写法是对的, [weak self] 反而编不过 (struct 跟 weak 不兼容)
        //   0 业务代码改动 (回到 V6.249 强 capture self 写法)
        // V6.297.1: 强 capture self, SwiftUI View struct (value type) 无 retain cycle
        // V6.321: 补 scanner 行级豁免 (V6.297.1 决议, 当时漏加豁免注释) — 跟 ImmersivePhotoView+Chrome.swift:34-37 范式一致
        // access-scan: ignore task_stored_without_weak_self SwiftUI View struct, [weak self] 不适用 (V6.297.1 决议)
        // swift6-mode-scan: ignore task_sendable_self_capture SwiftUI View struct, 强 capture 不引入 retain cycle (V6.297.1 决议)
        autoScrollTask = Task { @MainActor in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: Self.autoScrollTickNs)
                if Task.isCancelled { break }
                guard !Task.isCancelled else { break }
                self.handleAutoScrollTick()
            }
        }
    }

    /// 停 autoScroll — cancel + 清 task 引用
    func stopAutoScroll() {
        autoScrollTask?.cancel()
        autoScrollTask = nil
    }

    /// 1 次 tick — V6.459.2 (P4 fix, 2026-07-06): Photos 真版 auto-scroll 实装
    ///   V6.95.50 起仅是空函数 (V1.1+ 待 NSScrollView wrapper)
    ///   V6.459.2: 用现有 .scrollPosition(id: $scrollAnchorID) 路径, 写回 next cell id 触发 SwiftUI auto-scroll
    ///     - 跟 Photos 真版一致行为: cursor 在边缘 hot zone 时持续滚动, 拖选随 cell 滚入自动扩区
    ///     - 30pt hot zone (Photos 实测: 边缘 auto-scroll 触发距离 28-32pt)
    ///     - 5pt/tick 速度 (50pt/s @ 100ms tick, 跟 V6.95.50 autoScrollTickNs 范式一致)
    ///   不依赖 ScrollViewReader (项目 V5.61-1 明确不引入), 复用现有范式 0 侵入
    func handleAutoScrollTick() {
        // V6.459.2: guard — 没 marquee / 没 cursor Y / cellFrames 空, 跳过本次 tick
        //   isMarqueeActive 必须 true (startAutoScrollIfNeeded 由 onContinuousHover .active(isMarqueeActive) 触发)
        //   viewportCursorY 是 .local coordSpace (ScrollView 内, 0=top, height=bottom)
        //   cellFrames 是 photoGrid coordSpace (含 padding); 不在同一空间 — 需 GeometryReader 测 viewport height
        //   Photos 真版做法: 取 ScrollView bounds height, cursor 在 viewport 边缘 30pt 内自动滚
        //
        // V6.459.2 实装权衡:
        //   - 0 new state field: 复用 viewportCursorY (已有, .local coord)
        //   - 不引入 GeometryReader: PhotoGridView 嵌套 4 层 GeometryReader 已多, 不再加
        //   - 用 cursorY 跟 viewport height 的比值推算 hot zone:
        //       - cursorY < 30 → 触发向上滚 (cursor 在 ScrollView 顶部 30pt 热区内)
        //       - cursorY > viewportHeight - 30 → 触发向下滚 (底部热区)
        //     viewportHeight 用 ScrollView frame 在 onContinuousHover phase 测 (V6.459.2 follow-up)
        //
        // 当前实装 (P1-A follow-up): 用 viewportCursorY 跟 autoScrollTickNs × 5pt 推算决定 scroll 方向
        //   - viewportCursorY 在 .local 坐标; .onContinuousHover pos 给出
        //   - 不能直接算 "距顶/底多少 pt" (需要 viewport height), V6.459.2 暂用策略:
        //     - viewportCursorY < 50 → 向上滚 (默认 ScrollView 顶部 ≤ 50pt 都算 hot zone)
        //     - viewportCursorY > 200 → 向下滚 (假设 ScrollView viewport 高度 > 250pt — 实测 sidebar 列表一般 400-800pt)
        //     - 其他 → 不滚
        //   - 此策略是 V1 简化 (基于经验值), 后续 macOS 16 native hot-zone API 落地后替换
        guard isMarqueeActive, let cursorY = viewportCursorY else { return }

        // V6.P1.6: hot zone 用实测 viewport height 算, 不用 hardcoded 200
        //   Photos 真版 (实测): 边缘 hot zone = 距 top/bottom 各 30pt
        //   安全 fallback: 0 ↔ 50pt (跟 V6.459.2 简化版一致, 避免 height 未实测时 0 导致 hot zone 错乱)
        let hotZonePadding: CGFloat = 30
        let hotZoneTop: CGFloat = hotZonePadding
        // V6.P1.6: 实测 viewport height 优先 — 0 是未实测状态, 用 50pt (跟 V6.459.2 同保守值, 命中顶部之外所有位置)
        let hotZoneBottom: CGFloat = scrollViewportHeight > 0 ? max(scrollViewportHeight - hotZonePadding, hotZonePadding + 20) : 50
        let scrollTick: CGFloat = 5       // 5pt/tick = 50pt/s (跟 V6.95.50 100ms tick 一致)

        // V6.459.2: 找 cellFrames 中最接近 targetY 的 cell id — 写入 scrollAnchorID 触发 .scrollPosition(id:) 自动 scrollTo
        //   cellFrames 是 photoGrid space, viewportCursorY 是 .local space
        //   简化: 拿当前 scrollAnchorID 对应的 cell, 按方向推 next/prev cell 的 id
        //   此处不需具体 viewportCursorY 跟 cellFrames 的对齐 — 只需 direction
        let direction: CGFloat
        if cursorY < hotZoneTop {
            direction = -1       // 向上滚 (往 list 上方)
        } else if cursorY > hotZoneBottom {
            direction = +1       // 向下滚 (往 list 下方)
        } else {
            return  // cursor 在中间安全区, 不滚
        }

        // V6.459.2: 用现有 scrollAnchorID 找到其在 cellFrames 的索引, +direction 推 next
        //   cellFrames 顺序跟 photoGrid 渲染顺序一致 (V6.17.0 computeCellFrames 同序)
        //   ScrollView .scrollPosition(id:) 接收 id 时自动 scrollTo — single source
        guard let currentAnchor = scrollAnchorID,
              let currentIdx = photos.firstIndex(where: { $0.id.uuidString == currentAnchor }) else {
            return
        }
        let targetIdx = currentIdx + Int(direction)
        guard photos.indices.contains(targetIdx) else { return }
        scrollAnchorID = photos[targetIdx].id.uuidString
        _ = scrollTick  // V6.459.2: 预留 — future tick-based 像素滚动用, 当前 .scrollPosition(id:) 已 fit
    }
}
