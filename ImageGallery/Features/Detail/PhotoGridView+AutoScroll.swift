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

import SwiftUI

extension PhotoGridView {
    // V6.95.50: tick 周期 — 0.1s (跟 Photos 实测 80pt/s 接近)
    fileprivate static let autoScrollTickNs: UInt64 = 100_000_000

    /// 启动 autoScroll 循环 task — 已在跑则跳过
    func startAutoScrollIfNeeded() {
        if autoScrollTask != nil { return }
        // V6.249 (A.27 hotfix): 删 [weak self] + guard let self — SwiftUI View 是 struct, 不会 retain cycle
        //   强 capture self → self.autoScrollTask 持有 task, task 闭包持有 self → cycle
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

    /// 1 次 tick — V1.1+ 加 hot zone 检测 (ScrollViewReader.scrollTo + cursor hot zone)
    ///  V6.95.50 简化: 删 .scrollDisabled 后让用户手动滚, 保留框架待 macOS 16 native
    func handleAutoScrollTick() {
        // 简化: 删 .scrollDisabled 后让用户手动滚 (P1-A 基础)
        //   SwiftUI ScrollView 不支持 native edge scroll, 真 P1-A 需要 NSScrollView wrapper
        //   (V1.1+ 考虑, V6.95.50 时间紧, 先做基础: 允许滚)
        // 保留 handleAutoScrollTick 框架, 后续 V1.1 可加 ScrollViewReader.scrollTo + hot zone 检测
    }
}
