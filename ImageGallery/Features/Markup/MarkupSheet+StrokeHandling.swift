//
//  MarkupSheet+StrokeHandling.swift
//  ImageGallery
//
//  Markup canvas stroke lifecycle helpers.
//

import AppKit

extension MarkupCanvasView {
    /// 鼠标按下 — 新笔画开始, 清 redoStack
    func startStroke(at windowPoint: NSPoint) {
        let p = convert(windowPoint, from: nil)
        // 新操作开始后 redo 链失效。
        redoStack.removeAll()
        let lineWidth: CGFloat
        switch currentTool {
        case .pen:
            lineWidth = currentStrokeWidth.rawValue
        case .marker:
            lineWidth = currentStrokeWidth.rawValue * 2
        case .eraser:
            lineWidth = 18
        }
        paths.append(MarkupPath(
            tool: currentTool,
            color: currentColor,
            lineWidth: lineWidth,
            points: [p]
        ))
        needsDisplay = true
    }

    /// 鼠标拖动 — 收集路径点, 触发 onChange 实时更新
    func continueStroke(at windowPoint: NSPoint) {
        let p = convert(windowPoint, from: nil)
        guard !paths.isEmpty else { return }
        paths[paths.count - 1].points.append(p)
        needsDisplay = true
        onChange?()
    }

    /// 鼠标释放 — 笔画结束, 触发 onChange final 更新
    func endStroke() {
        onChange?()
    }
}
