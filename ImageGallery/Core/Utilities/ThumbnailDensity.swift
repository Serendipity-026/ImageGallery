//
//  ThumbnailDensity.swift
//  ImageGallery
//
//  缩略图密度（Eagle 化工具栏引入）。
//  5 档离散值，替代原来的连续 Slider。
//  底层仍是 CGFloat（保持主内容缩略图尺寸接口稳定）。
//
//  .minimum 用 50pt 缩略图，提供类似 Photos.app 高密度浏览。
//

import Foundation

enum ThumbnailDensity: String, CaseIterable, Identifiable {
    case minimum  // 50pt，最高网格密度
    case compact  // 70pt，4x3 网格密度
    case small
    case medium
    case large

    var id: String { rawValue }

    /// 对应的实际缩略图大小（pt），数值由唯一 sizing policy 提供。
    var size: CGFloat {
        ThumbnailSizingPolicy.presetSize(for: self)
    }

    /// 本地化标签。
    var label: String {
        switch self {
        case .minimum: return Copy.thumbnailDensityMinimum
        case .compact: return Copy.thumbnailDensityCompact
        case .small:   return Copy.thumbnailDensitySmall
        case .medium:  return Copy.thumbnailDensityMedium
        case .large:   return Copy.thumbnailDensityLarge
        @unknown default: return Copy.thumbnailDensityMedium
        }
    }

    /// 图标：用点阵密度暗示
    /// - 最小 (50pt):  4×3 = 12 个点（密集 = 单格最小）
    /// - 极小 (70pt):  3×3 = 9 个点
    /// - 小   (110pt): 3×2 = 6 个点
    /// - 中   (200pt): 2×2 = 4 个点
    /// - 大   (240pt): 1×1 = 单个大方块
    /// .compact 加 .fill 后缀，和 3x3 outline 拉开视觉差异。
    var icon: String {
        switch self {
        case .minimum: return "square.grid.4x3.fill"
        case .compact: return "square.grid.3x3.fill"
        case .small:   return "square.grid.3x3"
        case .medium:  return IconNames.squareGrid2x2
        case .large:   return "square"
        @unknown default: return IconNames.squareGrid2x2
        }
    }

    /// toolbar segment 图标，使用填充网格并随密度递减单元数。
    var iconName: String {
        switch self {
        case .minimum: return "square.grid.4x3.fill"   // 12 cells visible
        case .compact: return "square.grid.3x3.fill"   // 9 cells
        case .small:   return "square.grid.3x2.fill"   // 6 cells
        case .medium:  return "square.grid.2x2.fill"   // 4 cells
        case .large:   return IconNames.squareFill            // 1 cell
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
