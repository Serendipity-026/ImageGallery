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

    /// 1 次 tick — V1.1+ 加 hot zone 检测 (ScrollViewReader.scrollTo + cursor hot zone)
    ///  V6.95.50 简化: 删 .scrollDisabled 后让用户手动滚, 保留框架待 macOS 16 native
    func handleAutoScrollTick() {
        // 简化: 删 .scrollDisabled 后让用户手动滚 (P1-A 基础)
        //   SwiftUI ScrollView 不支持 native edge scroll, 真 P1-A 需要 NSScrollView wrapper
        //   (V1.1+ 考虑, V6.95.50 时间紧, 先做基础: 允许滚)
        // 保留 handleAutoScrollTick 框架, 后续 V1.1 可加 ScrollViewReader.scrollTo + hot zone 检测
    }
}
