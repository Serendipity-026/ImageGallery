//
//  Base+Effects.swift
//  DesignTokens
//
//  阴影 token: ElevationStyle 与 4 个有真实调用点的层级。
//
//  取用方式统一为 `.shadow(color:radius:x:y:)` 四参数，所以每个层级暴露完整的
//  ElevationStyle 而不是单个 CGFloat。
//

import SwiftUI
import AppKit

// MARK: - 阴影

struct ElevationStyle {
    let color: Color
    let radius: CGFloat
    let x: CGFloat
    let y: CGFloat
}

nonisolated enum Elevation {
    /// Edge-attached inspector on compact windows, cast toward the content.
    static let inspectorOverlay = ElevationStyle(
        color: Color(nsColor: .shadowColor).opacity(0.20),
        radius: 18, x: -6, y: 0
    )
    /// 极高：popover / sheet / 详情浮层。图库右侧检视抽屉使用该层级。
    static let elevated = ElevationStyle(
        color: Color(nsColor: .shadowColor).opacity(0.20),
        radius: 12, x: 0, y: 4
    )

    /// 拖拽预览强阴影，表达元素被拿起的状态。
    static let dragging = ElevationStyle(
        color: Color(nsColor: .shadowColor).opacity(0.30),
        radius: 8, x: 0, y: 3
    )

    /// Toast 浮层阴影 (light)。
    static let toastLight = ElevationStyle(
        color: Color(nsColor: .shadowColor).opacity(0.15),
        radius: 8, x: 0, y: 3
    )
    /// Toast 浮层阴影 (dark)，暗色模式使用更深阴影。
    static let toastDark = ElevationStyle(
        color: Color(nsColor: .shadowColor).opacity(0.40),
        radius: 12, x: 0, y: 3
    )
    /// Toast 浮层阴影，调用方传 environment(\.colorScheme) 拿到的 ColorScheme。
    static func toast(for colorScheme: ColorScheme) -> ElevationStyle {
        colorScheme == .dark ? toastDark : toastLight
    }
}

#if DEBUG
extension EnvironmentValues {
    @Entry var simulateReducedTransparency = false
    @Entry var simulateIncreasedContrast = false
}
#endif

/// Contrast takes precedence when macOS enables both display preferences.
enum OverlayRendering {
    case material, opaque, highContrast

    static func resolve(reduceTransparency: Bool, increaseContrast: Bool) -> Self {
        if increaseContrast { return .highContrast }
        return reduceTransparency ? .opaque : .material
    }

    func fill(_ material: Material) -> AnyShapeStyle {
        self == .material ? AnyShapeStyle(material) : AnyShapeStyle(Surface.chrome)
    }

    var border: Color {
        switch self {
        case .material: Surface.separator
        case .opaque: Surface.textSecondary.opacity(0.55)
        case .highContrast: Surface.textSecondary
        }
    }

    var lineWidth: CGFloat {
        switch self {
        case .material: BorderWidth.hairline
        case .opaque: 1
        case .highContrast: BorderWidth.standard
        }
    }
}

struct OverlayPreferences: DynamicProperty {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    #if DEBUG
    @Environment(\.simulateReducedTransparency) private var simulated
    @Environment(\.simulateIncreasedContrast) private var simulatedContrast
    #endif

    var rendering: OverlayRendering {
        var opaque = reduceTransparency
        var strong = contrast == .increased || increaseContrastOverride
        #if DEBUG
        opaque = opaque || simulated
        strong = strong || simulatedContrast
        #endif
        return .resolve(reduceTransparency: opaque, increaseContrast: strong)
    }
}
