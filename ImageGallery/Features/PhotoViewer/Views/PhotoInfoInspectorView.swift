//
//  PhotoInfoInspectorView.swift
//  ImageGallery
//
//  V6.448 — PhotoDetail 大重构
//  右侧分组 Inspector 面板 (替代 inspectorOverlay 浮动 pill)
//
//  搬迁来源:
//    - ImmersivePhotoView+Chrome.swift inspectorOverlay (V6.431)
//      旧: 右侧 capsule pill, 单列 layout
//    - 现在: 真 macOS Inspector panel, 4 个分组 (基础信息/图片信息/文件位置/相册标签)
//
//  关键决策 (Q3=C): 默认 300pt + 可拖拽 resize (范围 280-340)
//
//  视觉规范 (macOS Photos 真版):
//   - .background(.regularMaterial) — 自动适配浅/深色
//   - section header: uppercase, secondary, Typography.caption
//   - key-value row: label (caption) + value (body, monospacedDigit)
//   - 显隐: 从右侧滑入 (transition .move(edge: .trailing) + .opacity)
//   - I 键 toggle (V6.435 P2.19)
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
/// Q3=C: 可拖拽 resize (范围 280-340, 默认 300)
struct PhotoInfoInspectorView: View {
    let photo: Photo?
    @Binding var width: CGFloat
    let onClose: () -> Void

    /// resize 范围
    private let minWidth: CGFloat = 280
    private let maxWidth: CGFloat = 340

    // V6.459.9.16 (P1.5 EXIF): 按需解析的 EXIF 快照
    //   - photo 切换时 .task(id:) 在 background queue 解析, 不阻塞主线程
    //   - nil = 还没解析完 / photo 为 nil
    //   - isEmpty = 整段 EXIF section 不渲染 (截图 / 老照片)
    @State private var photoEXIF: PhotoEXIF?
    // V6.P6.2 (Phase 6 inspector 打磨, 2026-07-07): EXIF section 可折叠 — 大 EXIF 段 (相机/镜头/光圈 7 项) 占视觉太多
    //   范式: macOS Photos 真版 Inspector EXIF 段默认折叠, 用户主动展开查看细节
    //   行为: 默认 true (展开), 用户点 chevron 折叠后, 仅 header 可见, 7 row 隐藏
    //   0 业务改动: 仅 inspectorSection 的视觉, EXIF 解析流程不变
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

                    // V6.459.9.16 (P1.5 EXIF): EXIF 段 — 仅 photoEXIF 非空时渲染
                    //   跟 macOS Photos 真版 Inspector "EXIF" 段一致
                    //   顺序: 相机 → 镜头 → 焦距 → 光圈 → 快门 → ISO → 拍摄时间
                    if let exif = photoEXIF, !exif.isEmpty {
                        // V6.P6.2 (Phase 6 inspector 打磨, 2026-07-07): EXIF section 加 collapse/expand toggle
                        //   行为: 用户点 chevron 在 header 上 toggle isEXIFExpanded, 7 row 隐藏/展开
                        //   视觉: macOS Photos 真版 Inspector EXIF 段默认折叠, header 上有 chevron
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
                // V6.P2.8 (Phase 2 大图打磨, 2026-07-07): 加 .id(photo?.id) + .transition + .animation
                //   改前: photo 变化时 row-level diff, 每个 Text/String 重渲 → 视觉"逐行跳字"
                //   改后: 整组 sections 视为 1 个子 view (id 锚定), photo 切换时整组 cross-fade
                //   范式: macOS Photos 真版切 photo 时 inspector 整组 cross-fade, 而非逐行跳
                //   0 业务改动: 仅加 3 行 .id + .transition + .animation, 内部 section content 不变
                .id(photo?.id ?? UUID())
                .transition(.opacity)
                .animation(Animations.quick, value: photo?.id)
            }

            Spacer(minLength: 0)
        }
        // V6.460+ 收口 (2026-07-07): 把 .task(id: photo?.id) 从 ScrollView 内部 Color.clear 挪到外层 VStack
        //   原结构 (V6.459.9.16): 挂在 ScrollView Content 顶端的 Color.clear.frame(height: 0) 上
        //     风险: SwiftUI ScrollView 内部 content 可能 lazy / offscreen-rebuild, Color.clear.view 的 task lifecycle 不可控
        //     用户快速滚动时 EXIF task 可能被 cancel → 解析结果丢失 → inspector 显示空 section
        //   改: 挂到外层 VStack — Inspector view lifecycle 稳定, photo 切换 .task(id:) 重跑更可靠
        //   行为兼容: photo?.id 变化触发 task 重跑, 内部 guard / photoEXIF 状态读写路径不变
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
    /// V6.P6.4 (Phase 6 inspector 打磨, 2026-07-07): 加 chevron grip 视觉锤
    ///   改前: 4pt 透明 Rectangle + cursor push + DragGesture — 0 visual feedback, 用户不知道这区域可拖
    ///   改后: 同 4pt hit area + hover 时显 chevron-left+chevron-right 双 chevron 图标 (== grip 视觉锤)
    ///         视觉: macOS Sonoma+ 真版 Inspector resize handle 风格 — 1pt 中线 + chevron grip, hover 强化
    ///   性能: hover 状态用 @State + Animations.standard, 0 性能开销
    @ViewBuilder
    private var resizeHandle: some View {
        // V6.P6.4: hover state local — cursor + grip 同时显
        let isHovered = hoverState
        ZStack {
            Rectangle()
                .fill(Color.clear)
                .frame(width: 4)
            // V6.P6.4: chevron grip — hover 显隐, 双箭头 (左 + 右) 居中
            //   视觉: 1.5pt Stroke, secondary 色 0.5 opacity → 1.0 hover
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

    // V6.P6.4: resize handle hover state (binding to view, 不污染 viewModel)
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
