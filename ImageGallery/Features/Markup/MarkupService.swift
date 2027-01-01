//
//  MarkupService.swift
//  ImageGallery
//
//  Markup image composition service.
//
//  macOS PencilKit 只有 PKDrawing (PKCanvasView 是 iOS-only),
//  所以用 NSBezierPath-based 自绘 (MarkupSheet.swift) + plist 序列化.
//
//  设计：
//  - 持久化 (写 photo.markupData + register undo + save context) 由
//    Data/Persistence/MarkupPersistence.save 负责, 本服务不做 SwiftData 访问
//  - compose: 显示时跟原图合成 (NSImage + NSBezierPath → NSImage)
//  - 不改原图文件 (PhotoStorage 路径), 标注独立存 SwiftData
//  - undo coalesceId="markup" (1s 窗内连续标注合并, 跟 rotate 模式一致)
//    由 MarkupPersistence.save 注册
//

import Foundation
import AppKit

enum MarkupService {
    // 合成原图 + 标注: 用 NSBezierPath 反序列化 plist
    //   markupData 是 plist 序列化的 MarkupPath 数组
    //
    // 当前 @MainActor 主线程执行；如后续大图合成成为瓶颈，可改为后台合成并按
    // photo.id + markupData hash 缓存结果。
    @MainActor
    static func compose(baseImage: NSImage, markupData: Data?) -> NSImage {
        guard let markupData else { return baseImage }
        guard let paths = deserializePaths(from: markupData), !paths.isEmpty else { return baseImage }

        let composite = NSImage(size: baseImage.size)
        composite.lockFocus()
        baseImage.draw(in: NSRect(origin: .zero, size: baseImage.size))
        for path in paths {
            stroke(
                points: path.points,
                lineWidth: path.lineWidth,
                color: path.color,
                isEraser: path.tool == .eraser
            )
        }
        composite.unlockFocus()
        return composite
    }

    /// Shared stroke renderer for composition and the live markup canvas.
    /// Eraser strokes use clear compositing so existing pixels are removed.
    @MainActor
    static func stroke(points: [NSPoint], lineWidth: CGFloat, color: NSColor, isEraser: Bool) {
        let bezier = NSBezierPath()
        bezier.lineWidth = lineWidth
        bezier.lineCapStyle = .round
        for (index, point) in points.enumerated() {
            if index == 0 { bezier.move(to: point) } else { bezier.line(to: point) }
        }
        if isEraser {
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current?.compositingOperation = .clear
            NSColor.black.setStroke()
            bezier.stroke()
            NSGraphicsContext.restoreGraphicsState()
        } else {
            color.setStroke()
            bezier.stroke()
        }
    }

    private static func deserializePaths(from data: Data) -> [CompositeMarkupPath]? {
        guard let array = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [[String: Any]] else { return nil }
        return array.compactMap { dict in
            guard let toolStr = dict["tool"] as? String,
                  let colorStr = dict["color"] as? String,
                  let pointsArr = dict["points"] as? [[String: Double]] else { return nil }
            let tool = CompositeTool(rawValue: toolStr) ?? .pen
            let color = NSColor.fromHex(colorStr) ?? .black
            let lineWidth = (dict["lineWidth"] as? NSNumber).map { CGFloat($0.doubleValue) }
                ?? defaultLineWidth(for: tool)
            let points = pointsArr.compactMap { p -> NSPoint? in
                guard let x = p["x"], let y = p["y"] else { return nil }
                return NSPoint(x: x, y: y)
            }
            return CompositeMarkupPath(tool: tool, color: color, lineWidth: lineWidth, points: points)
        }
    }

    private static func defaultLineWidth(for tool: CompositeTool) -> CGFloat {
        switch tool {
        case .pen: return 3
        case .marker: return 6
        case .eraser: return 18
        }
    }
}

// 服务端 compose 用的纯数据 path，不依赖 MarkupSheet 的 NSView 类型。
// swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 NSColor + NSPoint (AppKit, 非 Sendable)，用 @unchecked escape hatch，MarkupCanvasView 锁保护访问。
// Sync discipline: immutable snapshot created on the main thread; NSColor/NSPoint are read-only after construction.
struct CompositeMarkupPath: @unchecked Sendable {
    let tool: CompositeTool
    let color: NSColor
    let lineWidth: CGFloat
    let points: [NSPoint]
}

enum CompositeTool: String {
    case pen, marker, eraser
}
