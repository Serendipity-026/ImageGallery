//
//  ViewMode.swift
//  ImageGallery
//
//  Shared view-mode model used by settings, app menus, and the Photos-style main-window toolbar.
//

import Foundation
import SwiftUI

enum ViewMode: String, CaseIterable, Identifiable {
    case grid
    case list
    case timeline

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .grid: return IconNames.squareGrid2x2
        case .list: return IconNames.listBullet
        // V6.96.11 (P1-1 polish): timeline icon "calendar" → "chart.bar.doc.horizontal"
        //   之前 V5.74: "calendar" 表达"按日期分组"语义 OK,但跟 sort 段的 importedAt 时钟 icon 视觉重叠
        //   Photos 真版 timeline: 横向时间线 + 文档,语义"时间线浏览 = 文档按时间排列"
        //   chart.bar.doc.horizontal: 横向柱状图 + 文档 = 时间维度展示 + 文档内容
        //   macOS 14+ 提供,SF Symbols 5 catalog
        case .timeline: return "chart.bar.doc.horizontal"
        // V6.183.1: @unknown default 兜底 (V6.178 范式, 跟 label 段对齐)
        @unknown default: return IconNames.squareGrid2x2
        }
    }

    var label: String {
        switch self {
        case .grid: return Copy.layoutModeSquareFit
        case .list: return Copy.layoutModeList
        case .timeline: return Copy.viewModeTimeline
        // V6.178.5: @unknown default 兜底
        @unknown default: return Copy.layoutModeSquareFit
        }
    }
}
