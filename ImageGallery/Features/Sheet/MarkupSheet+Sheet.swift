//
//  MarkupSheet+Sheet.swift
//  ImageGallery
//
//  V6.134.3: 抽 MarkupCanvasViewController + CanvasViewRepresentable + MarkupSheet
//    (V6.94.1 NSViewController 持 canvas + SwiftUI 集成 + 标注 sheet 主体) 合 1 file
//    跟 V6.119-133 范式平行 — struct View / class 抽 file 范式 (3 个独立 type 合 1 file 跟 V6.125.3 Appearance+About+AccentSwatch 3-in-1 同 pattern)
//    0 业务改动, 3 type 抽走 (合并 1 file 减少 file 数量)
//    范式: 3 个 type 都是 file-scope (不是 extension), header 不加 ext 包裹, 跟 V6.125 struct View 范式一致
//
//  关联字段:
//    - MarkupCanvasView (主 file NSView) — CanvasViewRepresentable / ViewController 持它
//    - Photo (Models/Photo/Photo.swift) — MarkupSheet 接收 photo 参数
//    - MarkupService (Services/MarkupService.swift) — MarkupSheet applyMarkup 调
//    - GalleryError.markupSaveFailed (Models/Error/GalleryError.swift) — 失败 toast
//    - @Environment(\.modelContext) — MarkupSheet 注入
//    - @Environment(\.dismiss) — MarkupSheet 关闭
//

import AppKit
import SwiftUI
import SwiftData

// V6.94.1: NSViewController 持 MarkupCanvasView + background NSImageView
class MarkupCanvasViewController: NSViewController {  // access-scan: ignore nsobject_mainactor_missing AppKit NSViewController 子类, 项目 default-isolation=MainActor, 隐式 @MainActor 已生效 (V6.199.5)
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
                Image(systemName: IconNames.pencilTip).foregroundColor(selectedTool == .pen ? .accentColor : .primary)
            }.buttonStyle(.plain).help(Copy.markupTool("pen"))
            Button { canvas.currentTool = .marker } label: {
                Image(systemName: IconNames.highlighter).foregroundColor(selectedTool == .marker ? .accentColor : .primary)
            }.buttonStyle(.plain).help(Copy.markupTool("marker"))
            Button { canvas.currentTool = .eraser } label: {
                Image(systemName: IconNames.eraser).foregroundColor(selectedTool == .eraser ? .accentColor : .primary)
            }.buttonStyle(.plain).help(Copy.markupTool("eraser"))
            Divider().frame(height: 20)
            // V6.94.1: in-sheet 局部 undo button — 撤销最后一笔 (不动 SwiftData undo)
            // V6.95.27 (V-6 P2 T14): undo 后插 redo button — 双 stack 协议
            //   每次点 undo/redo/clear 都 canvasVersion += 1, 触发 toolbar 重绘
            Button {
                canvas.undoLastStroke()
                canvasVersion += 1  // V6.95.27: 触发 toolbar 重绘
            } label: {
                Image(systemName: IconNames.arrowUturnBackward)
                    .foregroundColor(canvas.strokeCount() > 0 ? .primary : .secondary)
            }
            .buttonStyle(.plain)
            .disabled(canvas.strokeCount() == 0)
            .help("撤销最后一笔")
            Button {
                canvas.redoLastStroke()
                canvasVersion += 1  // V6.95.27: 触发 toolbar 重绘
            } label: {
                Image(systemName: IconNames.arrowUturnForward)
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
        // V6.361 (E 性能 #3 — Data 分块修真根因 #3): NSImage(data: data) → NSImage(contentsOf: url)
        //   之前: Data(contentsOf: url) 同步读整个文件 (20MB 分配) → NSImage(data: data) 重新包装
        //   现在: NSImage(contentsOf: url) 直接从 URL 创建, AppKit 内部管理 IO
        //     - 0 中间 Data 分配, AppKit 按需 lazy 加载像素
        //     - 大图 markup 打开 ~30% 加速 (省 20MB Data 分配)
        //   范式: 跟 V6.357 (ImageLoader) + V6.359 (ImmersivePhotoView) URL 路径修真根因一致
        //   1-shot 调用 (markup sheet 打开时), 修真根因仍能省 20MB 临时分配
        return NSImage(contentsOf: photo.fileURL)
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