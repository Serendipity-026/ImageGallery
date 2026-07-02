//
//  MarkupSheet.swift
//  ImageGallery
//
//  V6.94.1: Markup Sheet (P0 #3)
//
//  macOS PencilKit 没有 PKCanvasView (iOS-only). 用 NSView + NSBezierPath 自绘替代.
//  设计：
//  - NSViewController 持 MarkupCanvasView (mouseDown/Draw 收集 bezier path)
//  - 序列化: NSBezierPath → CGPath → Data (CFPropertyList)
//  - 反序列化 + compose: MarkupService.compose 跟原图合成显示
//  - 工具栏: pen / marker / eraser + 颜色选择
//
// 触发: ContentView showingMarkup, ⌘M 走 NotificationCenter.markupRequested
//

import SwiftUI
import AppKit
import SwiftData

// V6.94.1: 自定义 NSView 收集鼠标路径 — macOS PencilKit 无 PKCanvasView
class MarkupCanvasView: NSView {
    var paths: [MarkupPath] = []
    // V6.95.27 (V-6 P2 T14): redo 双 stack — in-sheet 局部 ephemeral, 不进序列化
    //   T14 报告: '当前 undoLastStroke 改为 undo/redo 双 stack'
    //   协议: addPath 时清空 redoStack (标准 undo/redo 范式)
    //   undo: paths.removeLast() → push 到 redoStack
    //   redo: redoStack.removeLast() → push 到 paths
    private var redoStack: [MarkupPath] = []
    var currentTool: MarkupCanvasTool = .pen
    var currentColor: NSColor = .black
    // V6.95.27 (V-6 P2 T14): 粗细档 — 1/3/6pt 三档, pen+marker 共用
    //   draw 时 marker 跟 pen lineWidth 走倍率 2x (原 5:12 ≈ 1:2.4, 取 1:2)
    //   eraser 固定 18pt (不参与档位)
    var currentStrokeWidth: MarkupStrokeWidth = .medium
    var onChange: (() -> Void)?

    override var acceptsFirstResponder: Bool { true }
    override func mouseDown(with event: NSEvent) { startStroke(at: event.locationInWindow) }
    override func mouseDragged(with event: NSEvent) { continueStroke(at: event.locationInWindow) }
    override func mouseUp(with event: NSEvent) { endStroke() }

    private func startStroke(at windowPoint: NSPoint) {
        let p = convert(windowPoint, from: nil)
        // V6.95.27 (V-6 P2 T14): 新操作开始 → 清空 redoStack
        //   标准 undo/redo 范式: 一旦用户画了新笔, redo 链失效
        redoStack.removeAll()
        paths.append(MarkupPath(tool: currentTool, color: currentColor, points: [p]))
        needsDisplay = true
    }

    private func continueStroke(at windowPoint: NSPoint) {
        let p = convert(windowPoint, from: nil)
        guard !paths.isEmpty else { return }
        paths[paths.count - 1].points.append(p)
        needsDisplay = true
        onChange?()
    }

    private func endStroke() {
        onChange?()
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        for path in paths {
            let bezier = NSBezierPath()
            // V6.95.27 (V-6 P2 T14): 粗细走档位 — marker 跟 pen 比例 2x (原 5:12 ≈ 1:2.4 取 1:2)
            //   eraser 固定 18pt
            if path.tool == .eraser {
                bezier.lineWidth = 18
            } else {
                let baseWidth = path.tool == .marker ? currentStrokeWidth.rawValue * 2 : currentStrokeWidth.rawValue
                bezier.lineWidth = baseWidth
            }
            bezier.lineCapStyle = .round
            for (i, pt) in path.points.enumerated() {
                if i == 0 { bezier.move(to: pt) } else { bezier.line(to: pt) }
            }
            // V6.95.0: eraser 走 compositingOperation = .clear (真清除底下像素)
            //   之前画白色 = 在深色图上看似"擦除", 但实际只是覆盖白条, 反序列化再合成时
            //   旧标注仍存在. 现在用 .clear 模式真擦掉 canvas 自身的标注.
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

    // V6.95.27 (V-6 P2 T14): undo 走双 stack — pop paths 推到 redoStack
    //   V6.94.1 之前是单 stack, 撤销后无法 redo
    func undoLastStroke() {
        if !paths.isEmpty {
            let popped = paths.removeLast()
            redoStack.append(popped)
            needsDisplay = true
            onChange?()
        }
    }

    /// V6.95.27 (V-6 P2 T14): redo — pop redoStack 推回 paths
    func redoLastStroke() {
        if !redoStack.isEmpty {
            let popped = redoStack.removeLast()
            paths.append(popped)
            needsDisplay = true
            onChange?()
        }
    }

    /// V6.95.27 (V-6 P2 T14): redo 可用判定 — toolbar redo button disabled 状态
    func canRedo() -> Bool { !redoStack.isEmpty }

    func strokeCount() -> Int { paths.count }

    func serializeToData() -> Data? {
        // V6.94.1: 序列化为 plist — [{tool, color, points: [[x,y]...]}]
        let dicts = paths.map { path -> [String: Any] in
            [
                "tool": path.tool.rawValue,
                "color": path.color.hexString,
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
            let points = pointsArr.compactMap { p -> NSPoint? in
                guard let x = p["x"], let y = p["y"] else { return nil }
                return NSPoint(x: x, y: y)
            }
            return MarkupPath(tool: tool, color: color, points: points)
        }
        redoStack.removeAll()  // V6.95.27: load 跟 clear 协议一致
        needsDisplay = true
    }
}
