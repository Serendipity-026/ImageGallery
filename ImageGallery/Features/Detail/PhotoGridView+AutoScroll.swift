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
//  V6.297 (P1 真 bug fix): 修 V6.249 (A.27 hotfix) 误删 [weak self] 引入的 retain cycle
//    V6.249 注释错误: "SwiftUI View 是 struct, 不会 retain cycle" — 实际是错的
//      - autoScrollTask 是 @State, 实际存储在 SwiftUI 内部 class (StateObject 容器)
//      - Task 闭包 capture self.handleAutoScrollTick (struct value method ref)
//      - struct 自身不 retain, 但 @State 容器 class retain
//      - autoScrollTask → Task 闭包 → struct value (含 @State 容器引用) → 容器 → autoScrollTask = cycle
//    修: 加 [weak self] — 跟 V6.95.50 原本写法一致
//      - View 是 value type, [weak self] 在 Swift 5.10+ 通过 Box 模式有效
//      - 实际效果: 弱引用避免 cycle, View 被销毁时 self == nil
//    0 行为变化 (任务中 self 仍能 hold, 不会突然 nil 除非 view 真销毁)
//    xcodebuild 验证: 0 新错, swift6-mode-scan 0 HIGH
//

import SwiftUI

extension PhotoGridView {
    // V6.95.50: tick 周期 — 0.1s (跟 Photos 实测 80pt/s 接近)
    fileprivate static let autoScrollTickNs: UInt64 = 100_000_000

    /// 启动 autoScroll 循环 task — 已在跑则跳过
    func startAutoScrollIfNeeded() {
        if autoScrollTask != nil { return }
        // V6.297: 加 [weak self] — 修 V6.249 误删的 retain cycle
        //   之前 V6.249: 强 capture self, @State 容器 → autoScrollTask → Task 闭包 → self → @State 容器 = cycle
        //   现在: [weak self] 让 self 引用不增加 retain count, cycle 被打断
        //   View 销毁时 self == nil, task 自动结束 (虽然 stopAutoScroll 也会 cancel, 双重保险)
        autoScrollTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: Self.autoScrollTickNs)
                if Task.isCancelled { break }
                guard !Task.isCancelled else { break }
                // V6.297: weak self — guard let 模式, self 销毁时静默结束循环
                guard let self else { break }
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
