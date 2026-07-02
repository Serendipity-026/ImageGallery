//
//  MarkupSheet+StrokeHandling.swift
//  ImageGallery
//
//  V6.168.1: 从 MarkupSheet.swift 抽 startStroke / continueStroke / endStroke 3 个 private func (L43-L62) 到独立 file.
//  业务边界: 笔画生命周期 (开始/继续/结束) — NSView 鼠标事件触发路径点收集.
//
//  NSView 范式限制 (跟 V6.163 CategoryRowView 同):
//  - 3 个 override func (mouseDown/Draw/Draw) 必须留主 class, 不能跨 file extension
//  - 业务 func 可抽 (private → internal 跨 file 可见)
//
//  笔画业务核心:
//  - startStroke: 新笔画开始, 清 redoStack (V6.95.27 T14 undo/redo 范式)
//  - continueStroke: 收集路径点, 触发 onChange (实时更新)
//  - endStroke: 笔画结束, 触发 onChange (final 更新)
//

import AppKit

extension MarkupCanvasView {
    /// 鼠标按下 — 新笔画开始, 清 redoStack
    func startStroke(at windowPoint: NSPoint) {
        let p = convert(windowPoint, from: nil)
        // V6.95.27 (V-6 P2 T14): 新操作开始 → 清空 redoStack
        //   标准 undo/redo 范式: 一旦用户画了新笔, redo 链失效
        redoStack.removeAll()
        paths.append(MarkupPath(tool: currentTool, color: currentColor, points: [p]))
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
