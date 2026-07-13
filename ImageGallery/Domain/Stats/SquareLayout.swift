//
//  SquareLayout.swift
//  ImageGallery
//
//  Square grid cell sizing.
//  The cell side length is derived from available width, target row height, and
//  spacing so full rows exactly fill the available width while partial final
//  rows stay left-aligned.
//

import Foundation
import CoreGraphics

enum SquareLayout {
    /// .square 模式 cell 大小计算，填满 availableWidth。
    /// - Parameters:
    ///   - availableWidth: 单行可用宽（容器宽 - 边距）
    ///   - rowHeight: 用户偏好的目标 rowHeight
    ///   - cellSpacing: cell 间距
    /// - Returns: cell 边长（width = height，1:1 方形）
    ///
    /// 算法：
    /// 1. n = floor((availableWidth + spacing) / (rowHeight + spacing))
    ///    —— 算"按目标 rowHeight 能放几个 cell"
    /// 2. cellWidth = (availableWidth - (n-1) * spacing) / n
    ///    —— 把"可用宽"均分到 n 个 cell
    ///
    /// 例子（availableWidth=1100, rowHeight=200, spacing=4）：
    /// - n = floor((1100+4) / (200+4)) = floor(1104/204) = 5 cell / row
    /// - cellWidth = (1100 - 4*4) / 5 = 1084 / 5 = 216.8pt
    /// - 验证: 5 * 216.8 + 4 * 4 = 1100 ✓ 完美填满
    ///
    /// 例子（availableWidth=800, rowHeight=200, spacing=4）：
    /// - n = floor((800+4) / (200+4)) = floor(804/204) = 3 cell / row
    /// - cellWidth = (800 - 2*4) / 3 = 792 / 3 = 264pt
    /// - 验证: 3 * 264 + 2 * 4 = 800 ✓
    ///
    /// 例子（availableWidth=300, rowHeight=200, spacing=4, 极窄窗口）：
    /// - n = floor((300+4) / (200+4)) = floor(304/204) = 1 cell / row
    /// - cellWidth = (300 - 0) / 1 = 300pt
    /// - 验证: 1 * 300 + 0 * 4 = 300 ✓（窄窗口自适应放大）
    static func cellSize(availableWidth: CGFloat, rowHeight: CGFloat, cellSpacing: CGFloat) -> CGFloat {
        guard availableWidth > 0, rowHeight > 0 else { return rowHeight }
        let cellPlusSpacing = rowHeight + cellSpacing
        // floor((availableWidth + spacing) / (rowHeight + spacing)) = n 个 cell 填满
        let n = max(1, Int(floor((availableWidth + cellSpacing) / cellPlusSpacing)))
        // 把可用宽扣掉 cell 间距后均分到 n 个 cell
        return (availableWidth - CGFloat(n - 1) * cellSpacing) / CGFloat(n)
    }
}
