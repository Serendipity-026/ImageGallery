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
    @State private var session: PhotoEditingSession
    private var photo: Photo { session.photos[0] }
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

    init(photo: Photo, model: ContentViewModel? = nil) {
        self._session = State(initialValue: PhotoEditingSession(photos: [photo]))
        self.model = model
    }

    var body: some View {
        VStack(spacing: 0) {
            markupToolbar
            Divider()
            CanvasViewRepresentable(canvas: canvas, backgroundImage: loadBackgroundImage())
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(minWidth: 800, minHeight: 600)
        .accessibilityLabel(Copy.Accessibility.a11yMarkupEditor)
        .onAppear {
            session.begin()
            if let data = photo.markupData {
                canvas.loadFromData(data)
            }
            canvas.currentStrokeWidth = strokeWidth
            canvas.onChange = { canvasVersion += 1 }
        }
        .onChange(of: strokeWidth) { _, new in
            canvas.currentStrokeWidth = new
        }
        .onDisappear {
            canvas.onChange = nil
            session.end()
        }
    }

    private var markupToolbar: some View {
        HStack(spacing: Spacing.md) {
            // 显式依赖 canvasVersion，让 canRedo/strokeCount 实时刷新。
            let _ = canvasVersion
            // 工具选择
            Button {
                selectedTool = .pen
                canvas.currentTool = .pen
            } label: {
                Image(systemName: IconNames.pencilTip)
                    .foregroundStyle(selectedTool == .pen ? Surface.activeControl : Surface.textPrimary)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
                    .activeToolMark(selectedTool == .pen)
            }
            .buttonStyle(.plain)
            .help(Copy.Feedback.markupTool("pen"))
            .accessibilityLabel(Copy.Feedback.markupTool("pen"))
            .accessibilityAddTraits(selectedTool == .pen ? .isSelected : [])
            Button {
                selectedTool = .marker
                canvas.currentTool = .marker
            } label: {
                Image(systemName: IconNames.highlighter)
                    .foregroundStyle(selectedTool == .marker ? Surface.activeControl : Surface.textPrimary)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
                    .activeToolMark(selectedTool == .marker)
            }
            .buttonStyle(.plain)
            .help(Copy.Feedback.markupTool("marker"))
            .accessibilityLabel(Copy.Feedback.markupTool("marker"))
            .accessibilityAddTraits(selectedTool == .marker ? .isSelected : [])
            Button {
                selectedTool = .eraser
                canvas.currentTool = .eraser
            } label: {
                Image(systemName: IconNames.eraser)
                    .foregroundStyle(selectedTool == .eraser ? Surface.activeControl : Surface.textPrimary)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
                    .activeToolMark(selectedTool == .eraser)
            }
            .buttonStyle(.plain)
            .help(Copy.Feedback.markupTool("eraser"))
            .accessibilityLabel(Copy.Feedback.markupTool("eraser"))
            .accessibilityAddTraits(selectedTool == .eraser ? .isSelected : [])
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
            .help(Copy.Accessibility.markupUndoLastStroke)
            .accessibilityLabel(Copy.Accessibility.markupUndoLastStroke)
            Button {
                canvas.redoLastStroke()
                canvasVersion += 1
            } label: {
                Image(systemName: IconNames.arrowUturnForward)
                    .foregroundColor(canvas.canRedo() ? .primary : .secondary)
            }
            .buttonStyle(.plain)
            .disabled(!canvas.canRedo())
            .help(Copy.Navigation.redo)
            .accessibilityLabel(Copy.Navigation.redo)
            // 粗细档：pen 1:1，marker 倍率 2x，eraser 固定 18pt。
            Picker(Copy.Action.markupStrokeWidthLabel, selection: $strokeWidth) {
                ForEach(MarkupStrokeWidth.allCases) { w in
                    Text(w.displayName).tag(w)
                }
            }
            .pickerStyle(.segmented)
            .frame(width: 100)
            .help(Copy.Accessibility.markupStrokeWidth)
            // 颜色选择
            ForEach(MarkupPaletteColor.allCases) { color in
                Button {
                    selectedColor = color.nsColor
                    canvas.currentColor = color.nsColor
                } label: {
                    Circle().fill(Color(color.nsColor)).frame(width: 16, height: 16)
                        .overlay(
                            Circle().stroke(
                                selectedColor == color.nsColor ? Surface.activeControl : Surface.textSecondary.opacity(0.3),
                                lineWidth: BorderWidth.selected
                            )
                        )
                }
                .buttonStyle(.plain)
                .help(color.displayName)
                .accessibilityLabel(color.displayName)
                .accessibilityAddTraits(selectedColor == color.nsColor ? .isSelected : [])
            }
            Spacer()
            Button(Copy.Feedback.markupSheetCancel, role: .cancel) { session.end(); dismiss() }
                .sheetSecondaryActionStyle()
                .keyboardShortcut(.cancelAction)
            Button(Copy.Feedback.markupSheetDone) { save() }
                .keyboardShortcut(.defaultAction)
                .sheetPrimaryActionStyle()
        }
        .padding(Spacing.md)
    }

    private func loadBackgroundImage() -> NSImage? {
        // Let AppKit load from URL directly instead of materializing an intermediate Data buffer.
        return NSImage(contentsOf: photo.fileURL)
    }

    private func save() {
        guard let data = canvas.serializeToData() else {
            model?.present(GalleryError.markupSaveFailed(underlying: MarkupSheetSaveError.serializationFailed))
            return
        }
        // Save errors route through the shared GalleryError presenter.
        let saved = session.apply { photos in
            MarkupPersistence.save(
                data,
                to: photos[0],
                in: photos[0].modelContext ?? modelContext,
                undoManager: model?.undoManager
            ) { [weak model] err in
                model?.present(GalleryError.markupSaveFailed(underlying: err))
            }
        }
        if saved {
            dismiss()
        }
    }
}

private enum MarkupSheetSaveError: LocalizedError {
    case serializationFailed

    var errorDescription: String? {
        switch self {
        case .serializationFailed: return "Markup data could not be serialized."
        }
    }
}

private enum MarkupPaletteColor: CaseIterable, Identifiable {
    case black, red, orange, yellow, green, blue, purple

    var id: Self { self }

    var nsColor: NSColor {
        switch self {
        case .black: return .black
        case .red: return .red
        case .orange: return .orange
        case .yellow: return .yellow
        case .green: return .green
        case .blue: return .blue
        case .purple: return .purple
        }
    }

    var displayName: String {
        switch self {
        case .black: return Copy.Models.accentColorGraphite
        case .red: return Copy.Models.accentColorRed
        case .orange: return Copy.Models.accentColorOrange
        case .yellow: return Copy.Models.accentColorYellow
        case .green: return Copy.Models.accentColorGreen
        case .blue: return Copy.Models.accentColorBlue
        case .purple: return Copy.Models.accentColorPurple
        }
    }
}
