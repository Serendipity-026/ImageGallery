//
//  MarkupSheet+Types.swift
//  ImageGallery
//
//  Markup canvas data types and tool options.
//

import AppKit

// swift6-mode-scan: ignore sendable_struct_missing 内部含 NSColor (AppKit, 非 Sendable), 用 @unchecked escape hatch；MarkupCanvasView 锁保护访问。
// swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 NSColor + NSPoint (AppKit, 非 Sendable), 用 @unchecked escape hatch；MarkupCanvasView 锁保护访问。
// Sync discipline: mutable points are confined to the main-thread MarkupCanvasView; only finished value copies cross boundaries.
struct MarkupPath: @unchecked Sendable {
    let tool: MarkupCanvasTool
    let color: NSColor
    /// Concrete width captured when the stroke begins. Existing strokes must
    /// not visually change when the user selects a width for the next stroke.
    let lineWidth: CGFloat
    var points: [NSPoint]
}

enum MarkupCanvasTool: String {
    case pen, marker, eraser
}

/// 粗细档 — 1/3/6pt 三档, pen+marker 共用。
///   draw 时 marker 倍率 2x: 1→2, 3→6, 6→12
///   eraser 固定 18pt 不参与档位
enum MarkupStrokeWidth: CGFloat, CaseIterable, Identifiable {
    case thin = 1
    case medium = 3
    case thick = 6
    var id: CGFloat { rawValue }
    /// 用户可见 label (mm/pt 映射 — 1pt ≈ 0.35mm, 简化为 '细/中/粗')
    var displayName: String {
        switch self {
        case .thin: return Copy.Action.markupStrokeThin
        case .medium: return Copy.Action.markupStrokeMedium
        case .thick: return Copy.Action.markupStrokeThick
        // @unknown default 兜底。
        @unknown default: return Copy.Action.markupStrokeMedium
        }
    }
}
