//
//  ThumbnailLayoutMode.swift
//  ImageGallery
//
//  Thumbnail layout preference used by Settings and legacy toolbar paths.
//  Raw values 0 and 1 belonged to removed grid modes; unknown stored values
//  fall back to .squareFit through Settings normalization.
//

import Foundation
import CoreGraphics

enum ThumbnailLayoutMode: Int, CaseIterable, Identifiable {
    case squareFit = 2  // 固定列数、保持原比例的照片网格。
    case list = 3       // 设置入口；选中后由 ContentViewModel 切到 ViewMode.list。

    var id: Int { rawValue }

    /// 默认使用固定列数的按比例 photo grid。
    static let defaultValue: ThumbnailLayoutMode = .squareFit

    var displayName: String {
        switch self {
        // 名称保留“网格”，实际布局为固定列数的原比例照片墙。
        case .squareFit: return Copy.layoutModeSquareFit
        case .list:       return Copy.layoutModeList
        @unknown default: return Copy.layoutModeSquareFit
        }
    }

    /// Icon used by settings controls.
    var icon: String {
        switch self {
        case .squareFit: return IconNames.squareGrid2x2
        case .list:      return IconNames.listBullet
        @unknown default: return IconNames.squareGrid2x2
        }
    }

    /// 兼容旧调用点的布局参数。
    /// 真实 grid 宽度由 GridLayout + SquareLayout.cellSize(availableWidth:) 动态计算。
    ///
    /// stretchLastRow 字段已删——所有模式末行都保持 targetRowHeight (左对齐, Photos Days 风格)
    ///
    /// - Parameter rowHeight: 行高 (= thumbnailSize)
    /// - Returns: nil 表示调用方应交给 GridLayout 计算。
    func masonryParams(rowHeight: CGFloat) -> CGFloat? {
        switch self {
        case .squareFit: return nil
        case .list:      return nil
        @unknown default: return nil
        }
    }
}
