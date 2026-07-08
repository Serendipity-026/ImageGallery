//
//  Base+Effects.swift
//  DesignTokens
//
//  V6.162.4: 抽 struct ElevationStyle + enum Elevation + enum Material → 独立 file
//    - 阴影系统 (V3.1 NEW): 4 个标准层级取代直接 .shadow() 调用
//      struct ElevationStyle (color/radius/x/y) + enum Elevation (none/subtle/card/floating/toast)
//      V3.6.14 暗色适配: shadow 用 NSColor.shadowColor 系统色 + 不同 alpha
//    - 材质 token (V4.0.0 NEW): enum Material (dropOverlay .regularMaterial)
//    - 跟 V6.154 Visual / V6.162.1/2/3 范式一致: 顶层类型整块抽到独立 file
//    - 主 file 83 → 22 (-61 行, -73%)
//    - 业务 0 改动, 引用方 Elevation.card / Elevation.toast / Material.dropOverlay 不变
//

import SwiftUI
import AppKit

// MARK: - 阴影（V3.1 NEW：微妙阴影系统）
//
// 4 个标准层级。取代直接 .shadow() 调用。
// V3.6.14 暗色适配：shadow 改用 NSColor.shadowColor 系统色 + 不同 alpha
// （之前 .black.opacity 暗色下几乎不可见）

struct ElevationStyle {
    let color: Color
    let radius: CGFloat
    let x: CGFloat
    let y: CGFloat
}

enum Elevation {
    /// 极轻：缩略图、按钮的 resting 状态
    /// V3.6.14: 暗色下用更高 alpha（0.10）让阴影可见
    static let subtle  = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.08), radius: 2,  x: 0, y: 1)
    /// V6.65 (Wave 2): 标准——浮层 card / 选中态 thumbnail
    ///   介于 subtle (resting) 和 prominent (popover) 之间, Photos 真版选中态 hover
    static let standard = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.12), radius: 4,  x: 0, y: 2)
    /// V6.65 (Wave 2): 强：hover 状态的缩略图 (原 strong, 改 prominent 更准确表达 hover lift)
    ///   替代 V3.6.14 strong——现在 prominent 用于 hover, elevated 用于浮层
    static let prominent = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.16), radius: 8, x: 0, y: 3)
    /// V6.65 (Wave 2): 极高：popover / sheet 浮层
    ///   Photos 真版 popover 阴影——比 prominent 更深 + 更远 y offset
    ///   适用: NSPopover / SwiftUI sheet / context menu
    static let elevated = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.20), radius: 12, x: 0, y: 4)
    /// V6.65 (Wave 2): 兼容——保留 strong alias 指向 elevated 防 regression
    ///   之前 V3.6.14 strong = 0.20/12pt → 现在 elevated 同值. 老调用点不破坏
    static let strong = elevated

    /// V6.95.4 (visual V-2.3): 拖拽预览强阴影 — 0.30/8pt/3
    ///   0.30 比 prominent (0.16) 强 1.87x, 表达"被拿起"破坏性视觉锤
    ///   radius 跟 y 跟 prominent 同步, 只需 color opacity 不同
    static let dragging = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.30), radius: 8, x: 0, y: 3)

    /// V6.95.35 (批 2 P1-2): 浮层极轻阴影 — 0.04/2pt/0
    ///   Photos 真版 immersive inspector 浮层阴影: 极轻 ambient, 几乎不可察
    ///   比 subtle (0.08) 弱 2x, 表达 "系统组件" 而非 "贴图" 的视觉语言
    ///   适用: ImmersivePhotoView 右侧 inspector 浮层, 跟 system material 联动
    static let floating = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.04), radius: 2,  x: 0, y: 0)
    /// V6.95.31 (polish P1-3 残部): toast 浮层阴影 (light) — 0.15/8pt/3
    ///   0.15 比 subtle (0.08) 强 1.87x, 表达 toast "浮出" 视觉锤
    ///   radius 跟 standard 同步, 只需 color opacity + y 偏移不同
    static let toastLight = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.15), radius: 8, x: 0, y: 3)
    /// V6.95.31 (polish P1-3 残部): toast 浮层阴影 (dark) — 0.40/12pt/3
    ///   dark mode 阴影需更深 (跟 ToastView V6.95.25 dark mode 调 sutil 同源)
    ///   0.40 是全代码库最深阴影 (比 elevated 0.20 强 2x), 表达 dark mode toast 视觉锤
    static let toastDark = ElevationStyle(color: Color(nsColor: .shadowColor).opacity(0.40), radius: 12, x: 0, y: 3)
    /// V6.95.31 (polish P1-3 残部): toast 浮层阴影 — colorScheme-aware
    ///   跟 Surface.selected(for: ColorScheme) / ratingUnfilled(for:) 同款双值族模式
    ///   调用方传 environment(\.colorScheme) 拿到的 ColorScheme
    static func toast(for colorScheme: ColorScheme) -> ElevationStyle {
        colorScheme == .dark ? toastDark : toastLight
    }
}
// MARK: - V4.0.0 NEW: 材质 token（集中管理 .regularMaterial / .quaternary 等）

enum Material {
    /// drop overlay 背景（半透明 + blur）
    ///   .regularMaterial: 全屏 overlay 需要视觉重量抢眼, 不调 .bar
    static let dropOverlay: AnyShapeStyle = AnyShapeStyle(.regularMaterial)
}
