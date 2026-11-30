//
//  MarkupSheet.swift
//  ImageGallery
//
//  macOS PencilKit 没有 PKCanvasView (iOS-only). 用 NSView + NSBezierPath 自绘替代.
//  设计：
//  - NSViewController 持 MarkupCanvasView (mouseDown/Draw 收集 bezier path)
//  - 序列化: NSBezierPath → CGPath → Data (CFPropertyList)
//  - 反序列化 + compose: MarkupService.compose 跟原图合成显示
//  - 工具栏: pen / marker / eraser + 颜色选择
//
// 触发: ContentView showingMarkup, ⌘M 走 focused main-window action
//

import SwiftUI
import AppKit
import SwiftData

// 自定义 NSView 收集鼠标路径 — macOS PencilKit 无 PKCanvasView。
class MarkupCanvasView: NSView {
    var paths: [MarkupPath] = []
    // Redo stack is local to the sheet and not serialized.
     var redoStack: [MarkupPath] = []
    var currentTool: MarkupCanvasTool = .pen
    var currentColor: NSColor = .black
    // 粗细档 — 1/3/6pt 三档, pen+marker 共用；eraser 固定 18pt。
    var currentStrokeWidth: MarkupStrokeWidth = .medium
    var onChange: (() -> Void)?

    override var acceptsFirstResponder: Bool { true }
    override func mouseDown(with event: NSEvent) { startStroke(at: event.locationInWindow) }
    override func mouseDragged(with event: NSEvent) { continueStroke(at: event.locationInWindow) }
    override func mouseUp(with event: NSEvent) { endStroke() }


    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        for path in paths {
            let bezier = NSBezierPath()
            bezier.lineWidth = path.lineWidth
            bezier.lineCapStyle = .round
            for (i, pt) in path.points.enumerated() {
                if i == 0 { bezier.move(to: pt) } else { bezier.line(to: pt) }
            }
            // Eraser uses clear compositing so existing markup pixels are really removed.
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
    }

    // Undo moves the last path to redoStack.
    func undoLastStroke() {
        if !paths.isEmpty {
            let popped = paths.removeLast()
            redoStack.append(popped)
            needsDisplay = true
            onChange?()
        }
    }

    /// Redo by moving the latest redo path back to paths.
    func redoLastStroke() {
        if !redoStack.isEmpty {
            let popped = redoStack.removeLast()
            paths.append(popped)
            needsDisplay = true
            onChange?()
        }
    }

    /// Redo availability for toolbar disabled state.
    func canRedo() -> Bool { !redoStack.isEmpty }

    func strokeCount() -> Int { paths.count }

    func serializeToData() -> Data? {
        // 序列化为 plist — [{tool, color, points: [[x,y]...]}]
        let dicts = paths.map { path -> [String: Any] in
            [
                "tool": path.tool.rawValue,
                "color": path.color.hexString,
                "lineWidth": Double(path.lineWidth),
                "points": path.points.map { ["x": Double($0.x), "y": Double($0.y)] }
            ]
        }
        return try? PropertyListSerialization.data(fromPropertyList: dicts, format: .binary, options: 0)
    }

    func loadFromData(_ data: Data) {
        guard let array = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [[String: Any]] else { return }
        paths = array.compactMap { dict in
            guard let toolStr = dict["tool"] as? String,
                  let colorStr = dict["color"] as? String,
                  let pointsArr = dict["points"] as? [[String: Double]] else { return nil }
            let tool = MarkupCanvasTool(rawValue: toolStr) ?? .pen
            let color = NSColor.fromHex(colorStr) ?? .black
            // Markup saved before width persistence used the former medium
            // defaults (pen 3pt, marker 6pt, eraser 18pt).
            let lineWidth = (dict["lineWidth"] as? NSNumber).map { CGFloat($0.doubleValue) }
                ?? defaultLineWidth(for: tool)
            let points = pointsArr.compactMap { p -> NSPoint? in
                guard let x = p["x"], let y = p["y"] else { return nil }
                return NSPoint(x: x, y: y)
            }
            return MarkupPath(tool: tool, color: color, lineWidth: lineWidth, points: points)
        }
        redoStack.removeAll()
        needsDisplay = true
    }

    private func defaultLineWidth(for tool: MarkupCanvasTool) -> CGFloat {
        switch tool {
        case .pen: return MarkupStrokeWidth.medium.rawValue
        case .marker: return MarkupStrokeWidth.medium.rawValue * 2
        case .eraser: return 18
        }
    }
}
