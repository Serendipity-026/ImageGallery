//
//  PhotoInfoInspectorView.swift
//  ImageGallery
//
//  Right-side grouped inspector panel for the large-photo viewer.
//
//  视觉规范 (macOS Photos 真版):
//   - SwiftUI `HSplitView` owns the content-scoped trailing column and resize
//   - section header: secondary, semibold caption
//   - key-value row: label (caption) + value (body, monospacedDigit)
//   - 显隐: Viewer-owned split-column state
//   - I 键 toggle
//
//  分组字段:
//   - 可编辑信息: note
//   - 基础信息: filename / capture date / dimensions / fileSize
//   - 文件位置: fileURL.path / folder.name (如果有)
//   - 相册标签: tags / rating / isFavoriteComputed
//

import AppKit
import SwiftUI

/// 右侧 Inspector 面板
struct PhotoInfoInspectorView: View {
    let photo: Photo?
    var metadata: PhotoMetadata? = nil
    var albumNames: [String] = []
    @Binding var isEditingText: Bool
    let onUpdateNote: (Photo, String) -> Bool
    var onUpdateCaptureDate: (Photo, Date) -> Bool = { _, _ in false }
    let onClose: () -> Void

    // EXIF section 可折叠。
    @State private var isEXIFExpanded: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Spacing.sm) {
                Text(Copy.toolbarInspectorLabel)
                    .font(.headline)

                Spacer()

                Button {
                    onClose()
                } label: {
                    Image(systemName: IconNames.xmark)
                        .font(Typography.caption2)
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(Copy.inspectorCloseLabel)
                .accessibilityLabel(Copy.inspectorCloseLabel)
                .accessibilityIdentifier("photoInfoInspectorClose")
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)

            Divider()

            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: PhotoInfoInspectorMetrics.sectionSpacing) {
                    if let photo {
                        inspectorSection(title: Copy.inspectorSectionEditable) {
                            Text(Copy.inspectorLabelNote)
                                .font(Typography.caption)
                                .foregroundStyle(.secondary)

                            PhotoNoteEditor(
                                photo: photo,
                                isEditingText: $isEditingText,
                                onCommit: onUpdateNote
                            )
                            .id(photo.id)
                        }

                        Divider()
                    }

                    inspectorSection(title: Copy.inspectorSectionBasic) {
                        inspectorRow(label: Copy.inspectorLabelFilename,
                                     value: photo?.filename ?? "—")
                        if let photo {
                            inspectorControlRow(label: Copy.inspectorLabelTakenAt) {
                                DatePicker(
                                    Copy.inspectorLabelTakenAt,
                                    selection: Binding(
                                        get: { metadata?.capturedAt ?? photo.importedAt },
                                        set: { _ = onUpdateCaptureDate(photo, $0) }
                                    ),
                                    displayedComponents: [.date, .hourAndMinute]
                                )
                                .labelsHidden()
                                .datePickerStyle(.field)
                                .controlSize(.small)
                                .accessibilityLabel(Copy.inspectorLabelTakenAt)
                                .accessibilityIdentifier("photoCaptureDateEditor")
                            }
                        }
                        inspectorRow(label: Copy.inspectorLabelDimensions,
                                     value: photo.map { Copy.imageDimensions(width: $0.width, height: $0.height) } ?? "—")
                        inspectorRow(label: Copy.inspectorLabelFileSize,
                                     value: photo.map { ByteCountFormatter.string(fromByteCount: $0.fileSize, countStyle: .file) } ?? "—")
                    }

                    Divider()

                    inspectorSection(title: Copy.inspectorSectionAlbum) {
                        if let tags = photo?.tags, !tags.isEmpty {
                            inspectorRow(label: Copy.inspectorLabelTags,
                                         value: tags.map(\.name).joined(separator: ", "))
                        } else {
                            inspectorRow(label: Copy.inspectorLabelTags,
                                         value: Copy.inspectorNoTags)
                        }
                        inspectorRow(label: Copy.inspectorLabelRating,
                                     value: ratingText(photo?.rating ?? 0))
                        inspectorRow(label: Copy.inspectorLabelFavorite,
                                     value: (photo?.isFavoriteComputed ?? false) ? "★" : "—")
                    }


                    Divider()

                    inspectorSection(title: Copy.inspectorSectionLocation) {
                        inspectorRow(label: Copy.inspectorLabelPath,
                                     value: photo?.fileURL.path ?? "—")
                        if !albumNames.isEmpty {
                            inspectorRow(label: Copy.inspectorLabelFolder,
                                         value: albumNames.joined(separator: ", "))
                        } else if let folder = photo?.folder {
                            inspectorRow(label: Copy.inspectorLabelFolder, value: folder.name)
                        }
                        if let photo {
                            Button {
                                NSWorkspace.shared.activateFileViewerSelecting([photo.fileURL])
                            } label: {
                                Label(Copy.revealInFinder, systemImage: IconNames.folder)
                            }
                            .controlSize(.small)
                            .accessibilityIdentifier("photoInfoRevealInFinder")
                        }
                    }

                    if let metadata, metadata.hasEXIFSummary {
                        Divider()

                        DisclosureGroup(isExpanded: $isEXIFExpanded) {
                            VStack(alignment: .leading, spacing: PhotoInfoInspectorMetrics.rowSpacing) {
                                if let camera = metadata.camera {
                                    inspectorRow(label: Copy.inspectorLabelCamera, value: camera)
                                }
                                if let lens = metadata.lens {
                                    inspectorRow(label: Copy.inspectorLabelLens, value: lens)
                                }
                                if let focal = metadata.formattedFocalLength {
                                    inspectorRow(label: Copy.inspectorLabelFocalLength, value: focal)
                                }
                                if let aperture = metadata.formattedAperture {
                                    inspectorRow(label: Copy.inspectorLabelAperture, value: aperture)
                                }
                                if let shutter = metadata.formattedShutterSpeed {
                                    inspectorRow(label: Copy.inspectorLabelShutter, value: shutter)
                                }
                                if let iso = metadata.iso {
                                    inspectorRow(label: Copy.inspectorLabelISO, value: "ISO \(iso)")
                                }
                            }
                            .padding(.top, Spacing.sm)
                        } label: {
                            HStack {
                                Text(Copy.inspectorSectionEXIF)
                                    .font(Typography.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityIdentifier("photoInfoEXIFDisclosure")
                    }
                }
                .padding(Spacing.md)
                // Treat sections as one unit so photo changes cross-fade instead of row-diffing.
                .id(photo?.id ?? UUID())
                .transition(.opacity)
                .animation(
                    Animations.resolved(Animations.imageReveal, reduceMotion: reduceMotion),
                    value: photo?.id
                )
            }

            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.toolbarInspectorLabel)
        .accessibilityIdentifier("photoInfoInspector")
    }

    /// section 容器 — header + rows
    @ViewBuilder
    private func inspectorSection<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: PhotoInfoInspectorMetrics.rowSpacing) {
            Text(title)
                .font(Typography.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            content()
        }
    }

    @ViewBuilder
    private func inspectorRow(label: String, value: String) -> some View {
        inspectorControlRow(label: label) {
            Text(value)
                .font(Typography.captionMono)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
                .contextMenu {
                    Button(Copy.copyAction) {
                        copyToPasteboard(value)
                    }
                }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label), \(value)")
    }

    @ViewBuilder
    private func inspectorControlRow<Content: View>(
        label: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Text(label)
                .font(Typography.caption)
                .foregroundStyle(.secondary)
                .frame(width: PhotoInfoInspectorMetrics.labelWidth, alignment: .leading)
            content()
        }
    }

    /// 评分星 — 0-5
    private func ratingText(_ rating: Int) -> String {
        guard rating > 0 else { return "—" }
        return String(repeating: "★", count: rating)
    }

    private func copyToPasteboard(_ value: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
    }
}

/// A photo-scoped draft editor. The child identity changes with the selected
/// photo, so its disappearing instance can flush the prior photo before the
/// next draft is initialized.
private struct PhotoNoteEditor: View {
    let photo: Photo
    @Binding var isEditingText: Bool
    let onCommit: (Photo, String) -> Bool

    @State private var draft: String
    @State private var committed: String
    @FocusState private var isFocused: Bool

    init(
        photo: Photo,
        isEditingText: Binding<Bool>,
        onCommit: @escaping (Photo, String) -> Bool
    ) {
        self.photo = photo
        self._isEditingText = isEditingText
        self.onCommit = onCommit
        self._draft = State(initialValue: photo.note)
        self._committed = State(initialValue: photo.note)
    }

    var body: some View {
        TextField(Copy.inspectorNotePlaceholder, text: $draft, axis: .vertical)
            .textFieldStyle(.plain)
            .font(Typography.body)
            .lineLimit(3...6)
            .padding(.horizontal, Spacing.sm)
            .padding(.vertical, Spacing.sm)
            .frame(maxWidth: .infinity, minHeight: 72, alignment: .topLeading)
            .background(
                RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
                    .fill(Color(nsColor: .textBackgroundColor).opacity(0.55))
            )
            .overlay {
                RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
                    .strokeBorder(
                        isFocused ? Color.accentColor.opacity(0.9) : Color.primary.opacity(0.12),
                        lineWidth: isFocused ? 1.5 : 1
                    )
            }
            .focused($isFocused)
            .accessibilityLabel(Copy.inspectorLabelNote)
            .accessibilityHint(Copy.inspectorNoteAccessibilityHint)
            .accessibilityIdentifier("photoInfoNoteEditor")
            .task(id: draft) {
                guard draft != committed else { return }
                do {
                    try await Task.sleep(for: .milliseconds(650))
                } catch {
                    return
                }
                guard !Task.isCancelled else { return }
                commitDraft()
            }
            .onChange(of: isFocused) { _, focused in
                isEditingText = focused
                if !focused { commitDraft() }
            }
            .onChange(of: photo.note) { _, persistedValue in
                guard persistedValue != committed else { return }
                committed = persistedValue
                if !isFocused {
                    draft = persistedValue
                }
            }
            .onDisappear {
                isEditingText = false
                commitDraft()
            }
    }

    private func commitDraft() {
        guard draft != committed else { return }
        let candidate = draft
        if onCommit(photo, candidate) {
            committed = candidate
        } else {
            draft = committed
        }
    }
}

nonisolated enum PhotoInfoInspectorMetrics {
    static let minimumWidth: CGFloat = 280
    static let idealWidth: CGFloat = 300
    static let maximumWidth: CGFloat = 340
    static let labelWidth: CGFloat = 72
    static let rowSpacing: CGFloat = 8
    static let sectionSpacing: CGFloat = 16
}
