//
//  BatchRenameSheet.swift
//  ImageGallery
//
//  Batch rename sheet with live filename previews.
//
//  UX:
//  - Title: "重命名 N 张照片"
//  - 模板输入: TextField + 提示可用占位符
//  - 实时 preview: 前 3 张 + "等 N 个"
//  - Within-batch conflict 警告
//  - Apply / Cancel 按钮
//
//  Live preview: 每次 keystroke 同步 re-render 前 3 张 (template 短, < 1ms)
//  不做 on-disk 探查 (IO), 真正冲突 apply 时由 ContentViewModel.batchRename 处理
//
//

import SwiftUI
import SwiftData

struct BatchRenameSheet: View {
    @State private var session: PhotoEditingSession
    private var photos: [Photo] { session.photos }
    /// Returns whether the rename transaction completed and was persisted.
    let onApply: ([Photo], String) -> Bool

    init(photos: [Photo], onApply: @escaping ([Photo], String) -> Bool) {
        self._session = State(initialValue: PhotoEditingSession(photos: photos))
        self.onApply = onApply
    }

    @Environment(\.dismiss) private var dismiss
    @State private var template: String = ""

    // MARK: - 派生

    private var trimmed: String {
        template.trimmingCharacters(in: .whitespaces)
    }

    private var isValid: Bool {
        !trimmed.isEmpty
    }

    private var isTemplateRenderable: Bool {
        guard isValid, let firstPhoto = photos.first else { return false }
        let originalBase = firstPhoto.fileURL.deletingPathExtension().lastPathComponent
        return (try? BatchRenameTemplate.render(
            template: trimmed,
            index: 1,
            totalCount: photos.count,
            originalFilename: originalBase
        )) != nil
    }

    private var canApply: Bool {
        isValid && isTemplateRenderable
    }

    /// Live preview: 前 3 张渲染结果 (basename.ext 形式)
    private var previews: [(index: Int, name: String)] {
        guard isValid, !photos.isEmpty else { return [] }
        return photos.prefix(3).enumerated().compactMap { (i, photo) -> (Int, String)? in
            let originalBase = photo.fileURL.deletingPathExtension().lastPathComponent
            let ext = photo.fileURL.pathExtension
            guard let rendered = try? BatchRenameTemplate.render(
                template: trimmed, index: i + 1, totalCount: photos.count,
                originalFilename: originalBase
            ) else { return nil }
            let fullName = ext.isEmpty ? rendered : "\(rendered).\(ext)"
            return (i + 1, fullName)
        }
    }

    /// Within-batch collision 检测 (渲染后 dedup)
    private var withinBatchCollisionCount: Int {
        let rendered = previews.map(\.name)
        return rendered.count - Set(rendered).count
    }

    // MARK: - Body

    var body: some View {
        AppDialog(title: Copy.Navigation.batchRenameSheetTitle(photos.count), width: 440) {
            // 模板输入
            VStack(alignment: .leading, spacing: Spacing.xs) {
                Text(Copy.Library.batchRenameTemplateTitle)
                    .font(Typography.subheadline)
                    .foregroundStyle(Surface.textSecondary)
                Text(Copy.Navigation.batchRenameTokenHint)
                    .font(Typography.caption)
                    .foregroundStyle(Surface.textSecondary)
                    .lineSpacing(Spacing.xxs)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("batchRenameHint")
                TextField(formPrompt: Copy.Navigation.batchRenameTemplatePlaceholder, text: $template)
                    .accessibilityIdentifier("batchRenameTemplate")
                    .formField(error: isValid && !isTemplateRenderable ? Copy.Navigation.batchRenameTemplateInvalid : nil)
                    .onSubmit {
                        applyIfValid()
                    }
            }

            // Preview 区
            if !previews.isEmpty {
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    HStack(spacing: Spacing.xs) {
                        Text(Copy.Library.batchRenamePreviewTitle)
                            .font(Typography.subheadline)
                            .foregroundStyle(Surface.textSecondary)
                        if photos.count > 3 {
                            Text(Copy.Navigation.batchRenamePreviewSuffix(photos.count))
                                .font(Typography.caption)
                                .foregroundStyle(Surface.textSecondary)
                        }
                    }
                    ForEach(previews, id: \.index) { item in
                        HStack(spacing: Spacing.xsPlus) {
                            Text("\(item.index).")
                                .font(Typography.bodyMono)
                                .foregroundStyle(Surface.textSecondary)
                                .frame(width: 24, alignment: .trailing)
                            Text(item.name)
                                .font(Typography.bodyMono)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .help(item.name)
                        }
                    }
                }
            }

            // Within-batch collision 警告
            if withinBatchCollisionCount > 0 {
                Label(
                    Copy.Library.batchRenameCollisionWarning(withinBatchCollisionCount),
                    systemImage: IconNames.exclamationmarkTriangleFill
                )
                .font(Typography.caption)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundStyle(Surface.warningOrange)
            }

        } actions: {
            Button(Copy.Navigation.cancel, role: .cancel) {
                session.end()
                dismiss()
            }
            .sheetSecondaryActionStyle()
            .keyboardShortcut(.cancelAction)

            Button(Copy.Navigation.apply) {
                applyIfValid()
            }
            .sheetPrimaryActionStyle()
            .keyboardShortcut(.defaultAction)
            .disabled(!canApply)
            .accessibilityIdentifier("batchRenameApply")
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.Accessibility.a11yBatchRenamePanel)
        .onAppear { session.begin() }
        .onDisappear { session.end() }
    }

    private func applyIfValid() {
        guard canApply, session.apply({ onApply($0, trimmed) }) else { return }
        dismiss()
    }
}

// MARK: - Preview (canvas only)

#Preview {
    // Preview 需要 in-memory ModelContainer
    // #Preview 宏内 try! ModelContainer 失败时只影响 preview 渲染。
    let container = try! ModelContainer(
        for: Photo.self, Folder.self, Tag.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    let p1 = Photo(filename: "IMG_001.jpg", fileURL: URL(fileURLWithPath: "/tmp/preview1.jpg"),
                   fileSize: 100, width: 10, height: 10)
    let p2 = Photo(filename: "IMG_002.jpg", fileURL: URL(fileURLWithPath: "/tmp/preview2.jpg"),
                   fileSize: 100, width: 10, height: 10)
    let p3 = Photo(filename: "IMG_003.jpg", fileURL: URL(fileURLWithPath: "/tmp/preview3.jpg"),
                   fileSize: 100, width: 10, height: 10)
    let _ = container.mainContext.insert(p1)
    let _ = container.mainContext.insert(p2)
    let _ = container.mainContext.insert(p3)

    BatchRenameSheet(photos: [p1, p2, p3]) { _, _ in true }
}
