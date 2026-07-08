//
//  CategoryRowView+Animation.swift
//  ImageGallery
//
//  V6.141.2: 抽 CategoryRowView 动画 (animateChevronRotation + applyChevronSymbol) → CategoryRowView+Animation.swift
//    抽 1 段 (L189-L215, 27 行) — V5.9 / V5.68 chevron 旋转动画
//    V5.68: 改 image swap (不再用 frameCenterRotation 旋转), 改用 chevron.down 系统 symbol 替换
//    V6.95.22 (V-6 P1 T8): 0.18 → 0.20 — 跟 section expand/collapse 时长对齐
//    0 业务逻辑改动, 0 调用方变化
//
//  关联字段:
//    - CategoryRowView (主 file final class NSView) — 跨 file extension 共享 instance
//    - isExpanded (主 file Bool) — animateChevronRotation 调
//    - chevronView (主 file NSImageView) — animator().alphaValue 改
//    - currentChevronSymbol (主 file String) — applyChevronSymbol 存
//    - NSImage.systemSymbolName (AppKit) — applyChevronSymbol 调
//

import Foundation
import AppKit

extension CategoryRowView {
    /// V5.68: 改 image swap (不再用 frameCenterRotation 旋转)
    ///   原因: 9pt chevron.right 旋转 90° 视觉重量从'右'挪到'下', 用户感知像'箭头左移'
    ///   改用 chevron.down 系统 symbol 直接替换, 状态视觉 = 图标本身 (Photos 风格)
    ///   0.18s 动画期用 NSImageView animator 走 alpha 渐变 (image swap 一帧完成无中间态)
    // V6.166.34.7: 标 @MainActor — CategoryRowView: NSView 默认 @MainActor (V6.199.5)
    //   extension CategoryRowView 上的 method 默认 inferred actor; 但 Swift 6 strict mode 在 extension file 内
    //     推断为 nonisolated, 触发 "Call to main actor-isolated instance method 'animator()' in a synchronous nonisolated context"
    //   修: 显式标 @MainActor — chevronView / animator() 都跑在 main thread (AppKit UI)
    //   行为兼容: NSAnimationContext.runAnimationGroup 实际就是 main thread 同步调用, @MainActor 等价
    // V6.169.19: private -> internal — 主 file didSet 调 (V6.141 抽 file 漏改 access, V6.169.18 漏 func 只改 field)
    @MainActor
    func animateChevronRotation() {
        let targetSymbol = isExpanded ? IconNames.chevronDown : IconNames.chevronRight
        // V6.95.22 (V-6 P1 T8): 0.18 → 0.20 — 跟 section expand/collapse 时长对齐
        //   避免 section 0.20s + chevron fade 0.18s 结束点错开 20ms 的微小错拍
        // V6.459.9.12 (P0 崩溃修复): NSAnimationContext.runAnimationGroup closure body 拆两步
        //   之前 V6.459.9.4: 包 MainActor.assumeIsolated { ... } — 在 completion queue 上 trap
        //     "expected to be executed on the main actor" preconditionFailure
        //     → 报 "A bad access to memory terminated the process" (Swift runtime trap 走 SIGILL/SIGTRAP)
        //   修: completionHandler 改 DispatchQueue.main.async 派回 main thread
        //         跟 V6.459.9.4 MainActor.assumeIsolated 同语义但更安全 (assumeIsolated trap, DispatchQueue.main.async 不 trap)
        //       changes closure 保持原样 — NSAnimationContext 文档保证 changes 在 main thread 跑
        //   行为兼容: 动画效果 100% 一致 (fade-out + swap + fade-in), 只是 task 派发从同步变异步
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.20
            ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            // V5.68: alpha 渐变—先 fade out, swap image, fade in
            // NSAnimationContext.runAnimationGroup changes closure 文档保证 main thread, 直接调 @MainActor API
            self.chevronView.animator().alphaValue = 0
        } completionHandler: {
            // completionHandler AppKit 文档: 不保证 main thread (completion queue 调度), 不能直接 assumeIsolated
            //   DispatchQueue.main.async 派回 main runloop, 跟原 V6.166.34.7 同步行为等价
            DispatchQueue.main.async {
                self.applyChevronSymbol(targetSymbol)
                NSAnimationContext.runAnimationGroup { ctx in
                    ctx.duration = 0.12
                    self.chevronView.animator().alphaValue = 1
                }
            }
        }
    }

    /// V5.68: 抽 helper——直接 swap symbol image. 测试可同步调, 跳过动画
    func applyChevronSymbol(_ symbol: String) {
        chevronView.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
        currentChevronSymbol = symbol
    }
}
