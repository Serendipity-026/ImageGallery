//
//  MarkupSheet+Types.swift
//  ImageGallery
//
//  V6.134.2: 抽 struct MarkupPath + enum MarkupCanvasTool + enum MarkupStrokeWidth (V6.94.1 markup 3 type) 合 1 file
//    跟 V6.119-133 范式平行 — struct/enum 抽 file 范式 (跟 V6.127.2 CellSelectionState / V6.131.1 enum ViewMode 同 pattern)
//    0 业务改动, 3 type 抽走 (合并 1 file 减少 file 数量)
//
//  关联字段:
//    - MarkupCanvasView (主 file NSView) — 持有 paths [MarkupPath] 数组
//    - MarkupCanvasViewController (主 file NSViewController) — 持有 canvas
//    - MarkupSheet (主 file SwiftUI View) — V6.94.1 标注 sheet 主体
//    - 3 type 都给 MarkupCanvasView paths 序列化 (serializeToData / loadFromData) 用
//

import AppKit

// swift6-mode-scan: ignore sendable_struct_missing 内部含 NSColor (AppKit, 非 Sendable), 用 @unchecked escape hatch (V6.181 范式) — MarkupCanvasView 锁保护访问 (跟 MarkupService.swift:123 同模式)
// swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 NSColor + NSPoint (AppKit, 非 Sendable), 用 @unchecked escape hatch (V6.181 范式) — MarkupCanvasView 锁保护访问
struct MarkupPath: @unchecked Sendable {
    let tool: MarkupCanvasTool
    let color: NSColor
    var points: [NSPoint]
}

enum MarkupCanvasTool: String {
    case pen, marker, eraser
}

/// V6.95.27 (V-6 P2 T14): 粗细档 — 1/3/6pt 三档, pen+marker 共用
///   draw 时 marker 倍率 2x: 1→2, 3→6, 6→12
///   eraser 固定 18pt 不参与档位
///   Photos 真版 Markup 3-4 档粗细, 取 3 档平衡简洁 vs 表达力
enum MarkupStrokeWidth: CGFloat, CaseIterable, Identifiable {
    case thin = 1
    case medium = 3
    case thick = 6
    var id: CGFloat { rawValue }
    /// 用户可见 label (mm/pt 映射 — 1pt ≈ 0.35mm, 简化为 '细/中/粗')
    var displayName: String {
        switch self {
        case .thin: return "细"
        case .medium: return "中"
        case .thick: return "粗"
        // V6.178.7: @unknown default 兜底 — medium (中间档, 最常用)
        @unknown default: return "中"
        }
    }
}
