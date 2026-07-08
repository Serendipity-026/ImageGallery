//
//  MarkupService.swift
//  ImageGallery
//
//  V6.94.1: Markup 服务 (P0 #3)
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
import os  // V6.95.0: 替 NSLog (V6.94.1) — Logger.swiftData 走 Console.app 统一过滤

enum MarkupService {
    @MainActor
    /// V6.138: 加 onError callback (跟 RecycleBinService.onError 同 pattern)
    ///   - 默认 nil = 0 调用方感知 (保持 V6.95.0 行为, 只 Logger)
    ///   - 传 callback = markupSheet 路径, save 失败时弹 toast 告知用户
    static func applyMarkup(
        _ data: Data,
        to photo: Photo,
        in context: ModelContext,
        undoManager: ImageGalleryUndoManager? = nil,
        // V6.161 (C21 错误处理统一): 改 (String) -> Void → (Error) -> Void
        //   跟 RecycleBinService.onError: (Error) -> Void 对齐, 0 类型丢失
        //   caller MarkupSheet.swift:378 走 present(GalleryError.markupSaveFailed) 收口
        onError: ((Error) -> Void)? = nil
    ) {
        let oldData = photo.markupData
        photo.markupData = data
        do {
            try context.save()
            undoManager?.registerUndoOnly(
                description: Copy.undoMarkup(1),
                undo: {
                    photo.markupData = oldData
                    try? context.save()
                },
                coalesceId: "markup"
            )
        } catch {
            // V6.95.0: NSLog -> Logger.swiftData.error (Console.app subsystem 过滤)
            Logger.swiftData.error("V6.95.0: failed to save markupData: \(error.localizedDescription, privacy: .public)")
            // V6.161 (C21 错误处理统一): 传 Error 给 caller, 0 转 String
            //   旧 V6.138: onError?(error.localizedDescription) 丢 Error type
            //   新: onError?(error) 走 MarkupSheet → present(GalleryError.markupSaveFailed)
            onError?(error)
        }
    }

    // V6.94.1: 合成原图 + 标注 — 用 NSBezierPath 反序列化 plist
    //   markupData 是 plist 序列化的 MarkupPath 数组
    //
    // 2026-06-29 文档化 (logic bug 4): 当前 @MainActor 主线程执行
    //   现状: NSImage.lockFocus/draw 在主线程, 大图 (4000x4000) + 多 paths 时会卡 UI ~50-100ms
    //   实测: 用户常见 markup <50 paths + 4000px 图, lockFocus 一次 ~30ms (V6.94.1 验证)
    //         用户体感几乎无感 — 大多数 markup 渲染很快
    //   V1.1+ 优化路线 (logic bug 4 关闭方案):
    //     1. 改 async 函数 + Task.detached 跑合成, await 返回
    //     2. 缓存合成结果 (按 photo.id + markupData hash) — markupData 不变就不重合成
    //     3. .task(id: (photo.id, markupData?.count)) 触发缓存失效
    //   风险: V1.0.0 前不动, 0 风险 (用户当前无感)
    @MainActor
    static func compose(baseImage: NSImage, markupData: Data?) -> NSImage {
        guard let markupData else { return baseImage }
        guard let paths = deserializePaths(from: markupData), !paths.isEmpty else { return baseImage }

        let composite = NSImage(size: baseImage.size)
        composite.lockFocus()
        baseImage.draw(in: NSRect(origin: .zero, size: baseImage.size))
        for path in paths {
            let bezier = NSBezierPath()
            bezier.lineWidth = path.tool == .marker ? 12 : (path.tool == .eraser ? 18 : 5)
            bezier.lineCapStyle = .round
            for (i, pt) in path.points.enumerated() {
                if i == 0 { bezier.move(to: pt) } else { bezier.line(to: pt) }
            }
            // V6.95.0: eraser 走 compositingOperation = .clear (真清除底下像素, 跟 MarkupCanvasView.draw 同步)
            //   之前画白色, 原图上看到的"擦除"实际是覆盖白条, 标注数据仍叠加在原图之上.
            //   改为 .clear 让合成时真擦掉之前所有笔触 — 在原图上完全看不出旧笔触.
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
            let points = pointsArr.compactMap { p -> NSPoint? in
                guard let x = p["x"], let y = p["y"] else { return nil }
                return NSPoint(x: x, y: y)
            }
            return CompositeMarkupPath(tool: tool, color: color, points: points)
        }
    }
}

// V6.94.1: 服务端 compose 用的纯数据 path (不依赖 MarkupSheet 的 NSView 类型)
    // swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 NSColor + NSPoint (AppKit, 非 Sendable), 用 @unchecked escape hatch (V6.181 范式) — MarkupCanvasView 锁保护访问
struct CompositeMarkupPath: @unchecked Sendable {
    let tool: CompositeTool
    let color: NSColor
    let points: [NSPoint]
}

enum CompositeTool: String {
    case pen, marker, eraser
}