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

struct MarkupPath {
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
        }
    }
}

extension NSColor {
    var hexString: String {
        guard let rgbColor = usingColorSpace(.deviceRGB) else { return "#000000" }
        let r = Int(rgbColor.redComponent * 255)
        let g = Int(rgbColor.greenComponent * 255)
        let b = Int(rgbColor.blueComponent * 255)
        return String(format: "#%02X%02X%02X", r, g, b)
    }
    static func fromHex(_ hex: String) -> NSColor? {
        var hexClean = hex.trimmingCharacters(in: .whitespaces)
        if hexClean.hasPrefix("#") { hexClean.removeFirst() }
        guard hexClean.count == 6, let val = UInt32(hexClean, radix: 16) else { return nil }
        let r = CGFloat((val >> 16) & 0xFF) / 255.0
        let g = CGFloat((val >> 8) & 0xFF) / 255.0
        let b = CGFloat(val & 0xFF) / 255.0
        return NSColor(red: r, green: g, blue: b, alpha: 1)
    }
}

// V6.94.1: NSViewController 持 MarkupCanvasView + background NSImageView
class MarkupCanvasViewController: NSViewController {
    var canvas: MarkupCanvasView
    private let imageView = NSImageView()

    init(canvas: MarkupCanvasView) {
        self.canvas = canvas
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    var backgroundImage: NSImage? {
        didSet { imageView.image = backgroundImage }
    }

    override func loadView() {
        let container = NSView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
        container.wantsLayer = true
        container.layer?.backgroundColor = NSColor.black.cgColor

        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.imageAlignment = .alignCenter
        imageView.autoresizingMask = [.width, .height]
        container.addSubview(imageView)

        canvas.autoresizingMask = [.width, .height]
        canvas.frame = container.bounds
        container.addSubview(canvas)

        view = container
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        view.window?.makeFirstResponder(canvas)
    }
}

// V6.94.1: NSViewControllerRepresentable — macOS 14+ SwiftUI 集成
struct CanvasViewRepresentable: NSViewControllerRepresentable {
    let canvas: MarkupCanvasView
    let backgroundImage: NSImage?

    func makeNSViewController(context: Context) -> MarkupCanvasViewController {
        let vc = MarkupCanvasViewController(canvas: canvas)
        vc.backgroundImage = backgroundImage
        return vc
    }

    func updateNSViewController(_ vc: MarkupCanvasViewController, context: Context) {
        vc.backgroundImage = backgroundImage
        vc.canvas = canvas
    }
}

struct MarkupSheet: View {
    let photo: Photo
    // V6.138: 标注保存失败时弹 toast — MarkupSheet 接 ContentViewModel 走 enqueueToast
    //   默认 nil = 0 调用方感知 (保持 V6.95.0 行为, 只 Logger)
    var model: ContentViewModel? = nil
    @State private var canvas = MarkupCanvasView(frame: .zero)
    @State private var selectedTool: MarkupCanvasTool = .pen
    @State private var selectedColor: NSColor = .black
    // V6.95.27 (V-6 P2 T14): 粗细档 @State — toolbar 改它, canvas 同步
    @State private var strokeWidth: MarkupStrokeWidth = .medium
    // V6.95.27 (V-6 P2 T14): canvas 状态变化追踪 — NSView 内部状态不会触发 SwiftUI 重绘
    //   toolbar 显式调用 refreshCanvas() 递增此 counter, 触发 body 重计算
    //   undo / redo / clear / load 都会调它, 跟 V6.94.1 一样由 caller 负责
    @State private var canvasVersion: Int = 0
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        VStack(spacing: 0) {
            markupToolbar
            Divider()
            CanvasViewRepresentable(canvas: canvas, backgroundImage: loadBackgroundImage())
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 800, minHeight: 600)
        .accessibilityLabel("标注编辑")
        .onAppear {
            if let data = photo.markupData {
                canvas.loadFromData(data)
            }
            canvas.currentStrokeWidth = strokeWidth  // V6.95.27: 同步初始档位
            canvas.onChange = { /* V6.94.1 留空 — V6.95.27 toolbar 显式刷 */ }
        }
        .onChange(of: strokeWidth) { _, new in
            canvas.currentStrokeWidth = new  // V6.95.27: 档位变 → 同步 canvas
        }
    }

    private var markupToolbar: some View {
        HStack(spacing: Spacing.md) {
            // V6.95.27 (V-6 P2 T14): 显式依赖 canvasVersion — 撤销/重做/clear 后
            //   canvasVersion 递增, SwiftUI 重算 markupToolbar, canRedo/strokeCount 实时刷新
            let _ = canvasVersion
            // 工具选择
            Button { canvas.currentTool = .pen } label: {
                Image(systemName: "pencil.tip").foregroundColor(selectedTool == .pen ? .accentColor : .primary)
            }.buttonStyle(.plain).help(Copy.markupTool("pen"))
            Button { canvas.currentTool = .marker } label: {
                Image(systemName: "highlighter").foregroundColor(selectedTool == .marker ? .accentColor : .primary)
            }.buttonStyle(.plain).help(Copy.markupTool("marker"))
            Button { canvas.currentTool = .eraser } label: {
                Image(systemName: "eraser").foregroundColor(selectedTool == .eraser ? .accentColor : .primary)
            }.buttonStyle(.plain).help(Copy.markupTool("eraser"))
            Divider().frame(height: 20)
            // V6.94.1: in-sheet 局部 undo button — 撤销最后一笔 (不动 SwiftData undo)
            // V6.95.27 (V-6 P2 T14): undo 后插 redo button — 双 stack 协议
            //   每次点 undo/redo/clear 都 canvasVersion += 1, 触发 toolbar 重绘
            Button {
                canvas.undoLastStroke()
                canvasVersion += 1  // V6.95.27: 触发 toolbar 重绘
            } label: {
                Image(systemName: "arrow.uturn.backward")
                    .foregroundColor(canvas.strokeCount() > 0 ? .primary : .secondary)
            }
            .buttonStyle(.plain)
            .disabled(canvas.strokeCount() == 0)
            .help("撤销最后一笔")
            Button {
                canvas.redoLastStroke()
                canvasVersion += 1  // V6.95.27: 触发 toolbar 重绘
            } label: {
                Image(systemName: "arrow.uturn.forward")
                    .foregroundColor(canvas.canRedo() ? .primary : .secondary)
            }
            .buttonStyle(.plain)
            .disabled(!canvas.canRedo())
            .help("重做")
            // V6.95.27 (V-6 P2 T14): 粗细档 slider — Photos 真版 Markup 3 档范式
            //   1/3/6pt 档, pen 1:1 用, marker 倍率 2x (1→2, 3→6, 6→12)
            //   eraser 固定 18pt 不参与档位 (T14 报告明确)
            Picker("粗细", selection: $strokeWidth) {
                ForEach(MarkupStrokeWidth.allCases) { w in
                    Text(w.displayName).tag(w)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 100)
            .help("笔触粗细")
            // 颜色选择
            ForEach([NSColor.black, .red, .orange, .yellow, .green, .blue, .purple], id: \.self) { c in
                Button {
                    selectedColor = c
                    canvas.currentColor = c
                } label: {
                    Circle().fill(Color(c)).frame(width: 16, height: 16)
                        .overlay(Circle().stroke(selectedColor == c ? Color.accentColor : Color.gray.opacity(0.3), lineWidth: 2))
                }.buttonStyle(.plain)
            }
            Spacer()
            Button(Copy.markupSheetCancel) { dismiss() }.keyboardShortcut(.cancelAction)
            Button(Copy.markupSheetDone) { save() }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
        }
        .padding(Spacing.md)
    }

    private func loadBackgroundImage() -> NSImage? {
        guard let data = try? Data(contentsOf: photo.fileURL),
              let image = NSImage(data: data) else { return nil }
        return image
    }

    private func save() {
        guard let data = canvas.serializeToData() else { dismiss(); return }
        // V6.94.1: 用 @Environment modelContext 写 markupData (跟 rotate 等其他 operation 一致)
        // V6.138: 传 onError callback — save 失败时弹 toast 告知用户
        // V6.161 (C21 错误处理统一): 改走 present(GalleryError.markupSaveFailed) 替代 enqueueToast
        //   MarkupService.onError 签名同步改 (String) -> Void → (Error) -> Void (跟 RecycleBinService 对齐)
        //   旧: errorDesc String 丢 Error type, 走 Copy.markupSaveFailed 字面量
        //   新: present(_:) 走 .transient severity → enqueueToast, userMessage 走 GalleryError.userMessage
        MarkupService.applyMarkup(data, to: photo, in: modelContext) { [weak model] err in
            model?.present(GalleryError.markupSaveFailed(underlying: err))
        }
        dismiss()
    }
}