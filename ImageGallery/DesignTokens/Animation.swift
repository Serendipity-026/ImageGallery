//
//  Animation.swift
//  DesignTokens
//
//  V6.101.0 (P1-b): 从 DesignTokens.swift 拆出。
//  统一动画 token (V3.6.11 NEW), 减少散落 .animation / withAnimation 硬编码 duration。
//  V6.XX reduceMotion 支持。
//

import SwiftUI
// MARK: - 动效（V3.6.11 NEW：统一动画 token；V6.XX reduceMotion）
//
// 设计原则：
// - 增加 reduceMotionOverride 标志——系统开启"减少动态效果"时所有 token 返回 nil
// - V4.0.0: standard / medium 改从 easeInOut → spring
// - V4.0.0: springGentle 重命名为 interactive
//
// 用法：
// ```
// .animation(Animations.standard, value: isHovered)
// withAnimation(Animations.quick) { ... }
// ```

/// 全局减少动态效果标志——由 AppDelegate 在启动时从 NSWorkspace 读取并监听系统设置变化
var reduceMotionOverride: Bool = false

enum Animations {
    /// 按压反馈——macOS 原生按压几乎无动画，极短 50ms 避免闪烁
    static var press: Animation? { reduceMotionOverride ? nil : .easeInOut(duration: 0.05) }
    /// 快：150ms，多选 toggle、焦点切换、沉浸式淡入
    static var quick: Animation? { reduceMotionOverride ? nil : .easeInOut(duration: 0.15) }
    /// 标准 spring——hover、选中、Chrome 显示（macOS 系统默认弹簧曲线）
    static var standard: Animation? { reduceMotionOverride ? nil : .interactiveSpring }
    /// 中等 spring——视图模式切换、sidebar 显隐（同 standard，语义别名）
    static var medium: Animation? { reduceMotionOverride ? nil : .interactiveSpring }
    /// 弹性 spring：toast 弹出 / 选中 / sidebar 进出
    static var interactive: Animation? { reduceMotionOverride ? nil : .spring(response: 0.35, dampingFraction: 0.85) }
    /// V4.0.0 兼容别名——旧代码用 springGentle 的地方仍能编译
    static var springGentle: Animation? { interactive }
    /// V6.95.5 (visual V-3 P2-5): 极快淡入 (100ms) — 缩略图/图片加载完淡入
    ///   之前 PhotoThumbnailView:315 用 .easeOut(duration: 0.1) 字面量
    ///   100ms 是 macOS 真版图片淡入标准 (Photos.app / Finder)
    static var fadeIn: Animation? { reduceMotionOverride ? nil : .easeOut(duration: 0.1) }

    /// V6.95.7 (visual V-5 T4): toolbar hover 加速 — 100ms interactiveSpring
    ///   之前 ToolbarButtonStyle 用 Animations.standard (.interactiveSpring 默认 0.18s)
    ///   鼠标进入 0.18s 后才切 medium weight, 偏慢半拍 — Photos.app 真版 hover ~0.10s 几乎"跟手"
    ///   interactiveSpring 0.10s / 默认 damping 1.0 (无 overshoot, 跟手无弹跳)
    static var toolbarHover: Animation? { reduceMotionOverride ? nil : .interactiveSpring(response: 0.10) }
    /// V6.95.7: toolbar 按压加速 — 60ms easeOut
    ///   之前用 Animations.press (50ms easeInOut), 工具栏按压偏 eureka 一点 — Photos 真版极快
    ///   easeOut (60ms) 比 easeInOut 更适合按压: 立刻响应, 末端减速避免刺眼
    static var toolbarPress: Animation? { reduceMotionOverride ? nil : .easeOut(duration: 0.06) }
}

