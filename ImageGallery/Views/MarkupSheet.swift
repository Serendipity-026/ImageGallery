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
    var currentTool: MarkupCanvasTool = .pen
    var currentColor: NSColor = .black
    var onChange: (() -> Void)?

    override var acceptsFirstResponder: Bool { true }
    override func mouseDown(with event: NSEvent) { startStroke(at: event.locationInWindow) }
    override func mouseDragged(with event: NSEvent) { continueStroke(at: event.locationInWindow) }
    override func mouseUp(with event: NSEvent) { endStroke() }

    private func startStroke(at windowPoint: NSPoint) {
        let p = convert(windowPoint, from: nil)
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
            bezier.lineWidth = path.tool == .marker ? 12 : (path.tool == .eraser ? 18 : 5)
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

    // V6.94.1: 撤销最后一笔 (in-sheet 局部 undo, 跟 SwiftData undo 分开)
    func undoLastStroke() {
        if !paths.isEmpty {
            paths.removeLast()
            needsDisplay = true
            onChange?()
        }
    }

    func strokeCount() -> Int { paths.count }

    func clearAll() {
        paths.removeAll()
        needsDisplay = true
        onChange?()
    }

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
    @State private var canvas = MarkupCanvasView(frame: .zero)
    @State private var selectedTool: MarkupCanvasTool = .pen
    @State private var selectedColor: NSColor = .black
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
            canvas.onChange = { /* trigger SwiftUI redraw if needed */ }
        }
    }

    private var markupToolbar: some View {
        HStack(spacing: Spacing.md) {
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
            Button {
                canvas.undoLastStroke()
            } label: {
                Image(systemName: "arrow.uturn.backward")
                    .foregroundColor(canvas.strokeCount() > 0 ? .primary : .secondary)
            }
            .buttonStyle(.plain)
            .disabled(canvas.strokeCount() == 0)
            .help("撤销最后一笔")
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
        MarkupService.applyMarkup(data, to: photo, in: modelContext)
        dismiss()
    }
}