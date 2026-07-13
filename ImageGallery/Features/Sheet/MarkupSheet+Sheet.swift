//
//  MarkupSheet+Sheet.swift
//  ImageGallery
//
//  SwiftUI sheet and AppKit bridge for markup editing.
//

import AppKit
import SwiftUI
import SwiftData

// NSViewController 持 MarkupCanvasView + background NSImageView。
class MarkupCanvasViewController: NSViewController {  // access-scan: ignore nsobject_mainactor_missing AppKit NSViewController 子类, 项目 default-isolation=MainActor, 隐式 @MainActor 已生效。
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

// NSViewControllerRepresentable bridge for SwiftUI.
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
    // 标注保存失败时通过 ContentViewModel 统一呈现错误。
    var model: ContentViewModel? = nil
    @State private var canvas = MarkupCanvasView(frame: .zero)
    @State private var selectedTool: MarkupCanvasTool = .pen
    @State private var selectedColor: NSColor = .black
    // 粗细档 @State；toolbar 改它, canvas 同步。
    @State private var strokeWidth: MarkupStrokeWidth = .medium
    // NSView 内部状态不会触发 SwiftUI 重绘；递增 counter 触发 toolbar 刷新。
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
            canvas.currentStrokeWidth = strokeWidth
            canvas.onChange = {}
        }
        .onChange(of: strokeWidth) { _, new in
            canvas.currentStrokeWidth = new
        }
    }

    private var markupToolbar: some View {
        HStack(spacing: Spacing.md) {
            // 显式依赖 canvasVersion，让 canRedo/strokeCount 实时刷新。
            let _ = canvasVersion
            // 工具选择
            Button { canvas.currentTool = .pen } label: {
                Image(systemName: IconNames.pencilTip).foregroundColor(selectedTool == .pen ? .accentColor : .primary)
            }.buttonStyle(.plain).help(Copy.markupTool("pen"))
            Button { canvas.currentTool = .marker } label: {
                Image(systemName: IconNames.highlighter).foregroundColor(selectedTool == .marker ? .accentColor : .primary)
            }.buttonStyle(.plain).help(Copy.markupTool("marker"))
            Button { canvas.currentTool = .eraser } label: {
                Image(systemName: IconNames.eraser).foregroundColor(selectedTool == .eraser ? .accentColor : .primary)
            }.buttonStyle(.plain).help(Copy.markupTool("eraser"))
            Divider().frame(height: 20)
            // In-sheet 局部 undo/redo，不接入 SwiftData undo。
            Button {
                canvas.undoLastStroke()
                canvasVersion += 1
            } label: {
                Image(systemName: IconNames.arrowUturnBackward)
                    .foregroundColor(canvas.strokeCount() > 0 ? .primary : .secondary)
            }
            .buttonStyle(.plain)
            .disabled(canvas.strokeCount() == 0)
            .help("撤销最后一笔")
            Button {
                canvas.redoLastStroke()
                canvasVersion += 1
            } label: {
                Image(systemName: IconNames.arrowUturnForward)
                    .foregroundColor(canvas.canRedo() ? .primary : .secondary)
            }
            .buttonStyle(.plain)
            .disabled(!canvas.canRedo())
            .help("重做")
            // 粗细档：pen 1:1，marker 倍率 2x，eraser 固定 18pt。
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
                        .overlay(Circle().stroke(selectedColor == c ? Color.accentColor : Color.gray.opacity(0.3), lineWidth: BorderWidth.selected))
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
        // Let AppKit load from URL directly instead of materializing an intermediate Data buffer.
        return NSImage(contentsOf: photo.fileURL)
    }

    private func save() {
        guard let data = canvas.serializeToData() else { dismiss(); return }
        // Save errors route through the shared GalleryError presenter.
        MarkupService.applyMarkup(data, to: photo, in: modelContext) { [weak model] err in
            model?.present(GalleryError.markupSaveFailed(underlying: err))
        }
        dismiss()
    }
}
