//
//  MarkupService.swift
//  ImageGallery
//
//  Markup persistence and image composition service.
//
//  macOS PencilKit 只有 PKDrawing (PKCanvasView 是 iOS-only),
//  所以用 NSBezierPath-based 自绘 (MarkupSheet.swift) + plist 序列化.
//
//  设计：
//  - applyMarkup: 写 photo.markupData + register undo + save context
//  - compose: 显示时跟原图合成 (NSImage + NSBezierPath → NSImage)
//  - 不改原图文件 (PhotoStorage 路径), 标注独立存 SwiftData
//  - undo coalesceId="markup" (1s 窗内连续标注合并, 跟 rotate 模式一致)
//

import Foundation
import SwiftUI
import AppKit
import SwiftData
import os

enum MarkupService {
    @MainActor
    /// Saves markup data and reports save failures through the optional callback.
    /// The in-memory value is restored when persistence fails.
    @discardableResult
    static func applyMarkup(
        _ data: Data,
        to photo: Photo,
        in context: ModelContext,
        undoManager: ImageGalleryUndoManager? = nil,
        onError: ((Error) -> Void)? = nil
    ) -> Bool {
        let oldData = photo.markupData
        photo.markupData = data
        do {
            try context.save()
            undoManager?.registerUndoOnly(
                description: Copy.undoMarkup(1),
                affectedPhotoIDs: [photo.id],
                undo: {
                    photo.markupData = oldData
                    try? context.save()
                },
                coalesceId: "markup"
            )
            return true
        } catch {
            photo.markupData = oldData
            Logger.swiftData.error("failed to save markupData: \(error.localizedDescription, privacy: .private)")
            onError?(error)
            return false
        }
    }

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
            let bezier = NSBezierPath()
            bezier.lineWidth = path.lineWidth
            bezier.lineCapStyle = .round
            for (i, pt) in path.points.enumerated() {
                if i == 0 { bezier.move(to: pt) } else { bezier.line(to: pt) }
            }
            // Eraser 使用 clear compositing，和 MarkupCanvasView.draw 的擦除语义一致。
            if path.tool == .eraser {
                NSGraphicsContext.saveGraphicsState()
                NSGraphicsContext.current?.compositingOperation = .clear
                NSColor.black.setStroke()
                bezier.stroke()
                NSGraphicsContext.restoreGraphicsState()
            } else {
                path.color.setStroke()
                bezier.stroke()
            }
        }
        composite.unlockFocus()
        return composite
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
struct CompositeMarkupPath: @unchecked Sendable {
    let tool: CompositeTool
    let color: NSColor
    let lineWidth: CGFloat
    let points: [NSPoint]
}

enum CompositeTool: String {
    case pen, marker, eraser
}
