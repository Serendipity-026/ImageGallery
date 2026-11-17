//
//  ThumbnailDensity.swift
//  ImageGallery
//
//  缩略图密度（Eagle 化工具栏引入）。
//  5 档离散值，替代原来的连续 Slider。
//  底层仍是 CGFloat（保持主内容缩略图尺寸接口稳定）。
//
//  尺寸区间由 ThumbnailSizingPolicy 统一约束为 110–240pt，
//  5 档按 32.5pt 等差取整分布：110 / 142 / 175 / 207 / 240。
//

import Foundation

enum ThumbnailDensity: String, CaseIterable, Identifiable {
    case extraSmall // 110pt，最高网格密度
    case small      // 142pt
    case medium     // 175pt，默认档
    case large      // 207pt
    case extraLarge // 240pt

    var id: String { rawValue }

    /// 对应的实际缩略图大小（pt），数值由唯一 sizing policy 提供。
    var size: CGFloat {
        ThumbnailSizingPolicy.presetSize(for: self)
    }

    /// 本地化标签。
    var label: String {
        switch self {
        case .extraSmall: return Copy.thumbnailDensityExtraSmall
        case .small:      return Copy.thumbnailDensitySmall
        case .medium:     return Copy.thumbnailDensityMedium
        case .large:      return Copy.thumbnailDensityLarge
        case .extraLarge: return Copy.thumbnailDensityExtraLarge
        @unknown default: return Copy.thumbnailDensityMedium
        }
    }

    /// 图标：点阵密度随尺寸递减，最小档仍保持 9 格示意。
    /// - 最小 (110pt): 3×3 = 9 个点
    /// - 小   (142pt): 3×2 = 6 个点
    /// - 中   (175pt): 2×2 = 4 个点
    /// - 大   (207pt): 1×2 = 2 个点
    /// - 最大 (240pt): 1×1 = 单个大方块
    var icon: String {
        switch self {
        case .extraSmall: return "square.grid.3x3"
        case .small:      return "square.grid.3x2"
        case .medium:     return IconNames.squareGrid2x2
        case .large:      return "rectangle.grid.1x2"
        case .extraLarge: return "square"
        @unknown default: return IconNames.squareGrid2x2
        }
    }

    /// toolbar segment 图标，使用填充网格并随密度递减单元数。
    var iconName: String {
        switch self {
        case .extraSmall: return "square.grid.3x3.fill" // 9 cells
        case .small:      return "square.grid.3x2.fill" // 6 cells
        case .medium:     return "square.grid.2x2.fill" // 4 cells
        case .large:      return "rectangle.grid.1x2.fill" // 2 cells
        case .extraLarge: return IconNames.squareFill    // 1 cell
        @unknown default: return "square.grid.2x2.fill"
        }
    }

    /// 把任意 CGFloat 吸附到最近的档位
    static func nearest(to size: CGFloat) -> ThumbnailDensity {
        let clamped = ThumbnailSizingPolicy.clamp(size)
        return allCases.min(by: { abs($0.size - clamped) < abs($1.size - clamped) }) ?? .medium
    }

    /// ⌘+ 快捷键：返回比当前 size 大的下一档（顶到最大返回 nil）。
    static func larger(than size: CGFloat) -> ThumbnailDensity? {
        let current = nearest(to: size)
        let all = allCases
        guard let idx = all.firstIndex(of: current), idx < all.count - 1 else { return nil }
        return all[idx + 1]
    }

    /// ⌘- 快捷键：返回比当前 size 小的下一档（顶到最小返回 nil）。
    static func smaller(than size: CGFloat) -> ThumbnailDensity? {
        let current = nearest(to: size)
        let all = allCases
        guard let idx = all.firstIndex(of: current), idx > 0 else { return nil }
        return all[idx - 1]
    }
}
