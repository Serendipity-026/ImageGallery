//
//  PhotoInfoInspectorView.swift
//  ImageGallery
//
//  Right-side grouped inspector panel for the large-photo viewer.
//
//  视觉规范 (macOS Photos 真版):
//   - .background(.regularMaterial) — 自动适配浅/深色
//   - section header: uppercase, secondary, Typography.caption
//   - key-value row: label (caption) + value (body, monospacedDigit)
//   - 显隐: 从右侧滑入 (transition .move(edge: .trailing) + .opacity)
//   - I 键 toggle
//
//  分组字段:
//   - 基础信息: filename / importedAt / fileSize
//   - 图片信息: dimensions (width × height)
//   - 文件位置: fileURL.path / folder.name (如果有)
//   - 相册标签: tags / rating / isFavoriteComputed
//

import AppKit
import SwiftUI

/// 右侧 Inspector 面板
/// 可拖拽 resize (范围 280-340, 默认 300)
struct PhotoInfoInspectorView: View {
    let photo: Photo?
    @Binding var width: CGFloat
    let onClose: () -> Void

    /// resize 范围
    private let minWidth: CGFloat = 280
    private let maxWidth: CGFloat = 340

    // 按需解析的 EXIF 快照
    //   - photo 切换时 .task(id:) 在 background queue 解析, 不阻塞主线程
    //   - nil = 还没解析完 / photo 为 nil
    //   - isEmpty = 整段 EXIF section 不渲染 (截图 / 老照片)
    @State private var photoEXIF: PhotoEXIF?
    // EXIF section 可折叠。
    @State private var isEXIFExpanded: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            // 顶部 close bar
            HStack {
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
            }
            .padding(.horizontal, Spacing.md)
            .padding(.top, Spacing.sm)

            // 4 个分组
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    inspectorSection(title: Copy.inspectorSectionBasic) {
                        inspectorRow(label: Copy.inspectorLabelFilename,
                                     value: photo?.filename ?? "—")
                        inspectorRow(label: Copy.inspectorLabelImported,
                                     value: photo?.importedAt.formatted(date: .abbreviated, time: .shortened) ?? "—")
                        inspectorRow(label: Copy.inspectorLabelFileSize,
                                     value: photo.map { ByteCountFormatter.string(fromByteCount: $0.fileSize, countStyle: .file) } ?? "—")
                    }

                    Divider()

                    inspectorSection(title: Copy.inspectorSectionImage) {
                        inspectorRow(label: Copy.inspectorLabelDimensions,
                                     value: photo.map { Copy.imageDimensions(width: $0.width, height: $0.height) } ?? "—")
                    }

                    Divider()

                    inspectorSection(title: Copy.inspectorSectionLocation) {
                        inspectorRow(label: Copy.inspectorLabelPath,
                                     value: photo?.fileURL.path ?? "—")
                        if let folder = photo?.folder {
                            inspectorRow(label: Copy.inspectorLabelFolder,
                                         value: folder.name)
                        }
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

                    // EXIF 段仅在有解析结果时渲染。
                    //   跟 macOS Photos 真版 Inspector "EXIF" 段一致
                    //   顺序: 相机 → 镜头 → 焦距 → 光圈 → 快门 → ISO → 拍摄时间
                    if let exif = photoEXIF, !exif.isEmpty {
                        VStack(alignment: .leading, spacing: Spacing.md) {
                            HStack(spacing: 4) {
                                Text(Copy.inspectorSectionEXIF)
                                    .font(Typography.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .textCase(.uppercase)
                                    .tracking(0.8)
                                Spacer(minLength: 4)
                                Image(systemName: IconNames.chevronRight)
                                    .font(.system(size: 9, weight: .semibold))
                                    .foregroundStyle(.secondary.opacity(0.7))
                                    .rotationEffect(.degrees(isEXIFExpanded ? 90 : 0))
                                    .animation(Animations.standard, value: isEXIFExpanded)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { isEXIFExpanded.toggle() }
                            if isEXIFExpanded {
                                VStack(alignment: .leading, spacing: Spacing.md) {
                                    if let camera = exif.camera {
                                inspectorRow(label: Copy.inspectorLabelCamera, value: camera)
                            }
                            if let lens = exif.lens {
                                inspectorRow(label: Copy.inspectorLabelLens, value: lens)
                            }
                            if let focal = exif.focalLength {
                                inspectorRow(label: Copy.inspectorLabelFocalLength, value: focal)
                            }
                            if let aperture = exif.aperture {
                                inspectorRow(label: Copy.inspectorLabelAperture, value: aperture)
                            }
                            if let shutter = exif.shutterSpeed {
                                inspectorRow(label: Copy.inspectorLabelShutter, value: shutter)
                            }
                            if let iso = exif.iso {
                                inspectorRow(label: Copy.inspectorLabelISO, value: iso)
                            }
                            if let takenAt = exif.takenAt {
                                inspectorRow(label: Copy.inspectorLabelTakenAt, value: takenAt)
                            }
                                }
                            }
                        }
                    }
                }
                .padding(Spacing.md)
                // Treat sections as one unit so photo changes cross-fade instead of row-diffing.
                .id(photo?.id ?? UUID())
                .transition(.opacity)
                .animation(Animations.quick, value: photo?.id)
            }

            Spacer(minLength: 0)
        }
        // Keep EXIF loading on the outer inspector lifecycle, not inside lazy scroll content.
        .task(id: photo?.id) {
            guard let photo else {
                photoEXIF = nil
                return
            }
            let url = photo.fileURL
            let parsed = await Task.detached(priority: .userInitiated) {
                PhotoEXIFReader.read(url: url)
            }.value
            // 二次校验 — task 期间 photo 可能已切走
            if !Task.isCancelled {
                photoEXIF = parsed
            }
        }
        .frame(width: width)
        .background(.regularMaterial)
        .overlay(alignment: .leading) {
            // 左侧 drag handle (resize, Q3=C)
            resizeHandle
        }
        .accessibilityLabel(Copy.inspectorHelpToggle)
    }

    /// resize drag handle — 4pt 透明区域, hover 时显 chevron grip + resize cursor
    /// resize drag handle — 4pt 透明区域, hover 时显 chevron grip + resize cursor
    @ViewBuilder
    private var resizeHandle: some View {
        // Hover state drives both cursor and grip visibility.
        let isHovered = hoverState
        ZStack {
            Rectangle()
                .fill(Color.clear)
                .frame(width: 4)
            // Chevron grip shown only while hovering.
            HStack(spacing: 1) {
                Image(systemName: IconNames.chevronCompactLeft)
                    .font(.system(size: 8, weight: .bold))
                Image(systemName: IconNames.chevronCompactRight)
                    .font(.system(size: 8, weight: .bold))
            }
            .foregroundStyle(.secondary)
            .opacity(isHovered ? 0.85 : 0.0)
            .animation(Animations.toolbarHover, value: isHovered)
        }
        .contentShape(Rectangle())
        .onHover { hovering in
            hoverState = hovering
            if hovering {
                NSCursor.resizeLeftRight.push()
            } else {
                NSCursor.pop()
            }
        }
        .gesture(
            DragGesture()
                .onChanged { value in
                    // 拖左边 = width 增大 (因为 drag handle 在 left 边)
                    let newWidth = width - value.translation.width
                    width = min(max(newWidth, minWidth), maxWidth)
                }
        )
        .help(Copy.inspectorResizeHandleHelp)
    }

    // resize handle hover state (binding to view, 不污染 viewModel)
    @State private var hoverState: Bool = false

    /// section 容器 — header + rows
    @ViewBuilder
    private func inspectorSection<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(title)
                .font(Typography.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
            content()
        }
    }

    /// key-value row — label (caption) + value (body, monospacedDigit)
    @ViewBuilder
    private func inspectorRow(label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.sm) {
            Text(label)
                .font(Typography.caption)
                .foregroundStyle(.secondary)
                .frame(width: 64, alignment: .leading)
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
