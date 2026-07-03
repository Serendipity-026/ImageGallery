//
//  ViewMode+List.swift
//  ImageGallery
//
//  V6.131.2: 抽 PhotoListView + PhotoListRow (V3.5.20 Photos 风格列表视图) 合 1 file
//    跟 V6.119-130 范式平行 — struct View 抽 file 范式 (2 个独立 struct 合 1 file 跟 V6.125.2 Library+Language 同 pattern)
//    0 业务改动, 2 struct View 抽走
//
//  关联字段:
//    - Photo (Models/Photo/Photo.swift) — photos / onTap / onDoubleTap
//    - SelectionState (Models/SelectionState.swift, V3.6.52 合并) — selection binding
//    - SearchMatch.highlightRanges — PhotoListRow 用
//    - formatDate (private helper) — V3.5.20 Photos 紧凑风格时间格式
//

import Foundation
import SwiftUI

// MARK: - 列表视图（V3.5.20 Photos.app 风格）

struct PhotoListView: View {
    let photos: [Photo]
    // V3.6.52: 2 let (selectedIDs/singleSelectedID) 合并为 1 SelectionState
    let selection: SelectionState
    let searchText: String
    let onTap: (Photo) -> Void
    let onDoubleTap: (Photo) -> Void

    var body: some View {
        // 不用 List，用 ScrollView + VStack 自定义（List 默认样式不符合 Photos.app 紧凑感）
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(photos) { photo in
                    PhotoListRow(
                        photo: photo,
                        isInMultiSelect: selection.contains(photo.id),
                        isActive: selection.singleSelectedID == photo.id,
                        searchText: searchText
                    )
                    .contentShape(Rectangle())
                    .onTapGesture { onTap(photo) }
                    .onTapGesture(count: 2) { onDoubleTap(photo) }
                }
            }
            .padding(.vertical, Spacing.sm)
        }
        .background(Surface.canvas)
    }
}

// MARK: - 列表行（V3.5.20 Photos.app 紧凑风格）

struct PhotoListRow: View {
    let photo: Photo
    let isInMultiSelect: Bool
    let isActive: Bool
    let searchText: String

    @State private var isHovered = false
    // V4.38.0: 异步缩略图加载——避免列表快速滚动时 100px 缩略图主线程解码
    //   仿 PhotoGridView cell 模式（V3.6.26 沉淀，V4.4.0 加 loadFailed 区分）
    //   44x44 小尺寸——不引入 Shimmer 复杂度，加载中/失败同 fallback
    @State private var loadedImage: NSImage?
    @State private var loadFailed = false

    var body: some View {
        // V3.6.34: 同样 capture @Model 属性到 local（详见 PhotoGridView 同名注释）
        let capturedFileURL = photo.fileURL
        return HStack(spacing: Spacing.md) {
            // 缩略图（紧凑：44x44，比之前的 56 更小）
            ZStack(alignment: .topTrailing) {
                if let nsImage = loadedImage {
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    RoundedRectangle(cornerRadius: Radius.sm)
                        .fill(Palette.cellEmpty)
                        .overlay {
                            Image(systemName: IconNames.photo)
                                .foregroundStyle(.secondary)
                                .font(Typography.body)
                        }
                }
            }
            .frame(width: LayoutMetrics.buttonLg, height: LayoutMetrics.buttonLg)
            .clipShape(RoundedRectangle(cornerRadius: Radius.sm))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.sm)
                    .stroke(Surface.cardBorder, lineWidth: BorderWidth.hairline)  // 微妙边框（V3.5.20）
            )
            .overlay {
                if isInMultiSelect {
                    Image(systemName: IconNames.checkmarkCircleFill)
                        .font(Typography.body)
                        .foregroundStyle(.white, Color.accentColor)
                        .background(
                            Circle().fill(.background).padding(Spacing.xxs)
                        )
                        .padding(Spacing.xxs)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }
            }

            // 文件名
            // V5.7: 砍收藏星标——收藏 = 评分 ≥ 5，列表行只显示文件名
            HStack(spacing: Spacing.xs) {
                HighlightedText(text: photo.filename, query: searchText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(textColor)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // 尺寸（仅在有值时显示）
            if photo.width > 0 && photo.height > 0 {
                Text(Copy.imageDimensions(width: photo.width, height: photo.height))
                    .font(Typography.captionMono)
                    .foregroundStyle(textColor.opacity(0.7))
                    .frame(width: 100, alignment: .trailing)
            }

            // 文件大小
            Text(FileSizeFormatter.format(photo.fileSize))
                .font(Typography.captionMono)
                .foregroundStyle(textColor.opacity(0.7))
                .frame(width: 70, alignment: .trailing)

            // 导入时间
            Text(formatDate(photo.importedAt))
                .font(Typography.captionMono)
                .foregroundStyle(textColor.opacity(0.7))
                .frame(width: 110, alignment: .trailing)
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, Spacing.sm)
        .background(rowBackground)
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovered = hovering
        }
        // V3.6.33: List 视图也支持拖出到 Finder / 侧栏
        // V3.6.34: 同样 capture @Model 属性到 local（详见 PhotoGridView 同名注释）
        .draggable(capturedFileURL)
        // V4.38.0: 异步缩略图加载——photo.id 变化时自动取消旧 task
        //   maxPixelSize 100（44x44 cell 足够）
        .task(id: photo.id) {
            loadFailed = false
            let img = await ImageLoader.loadImageAsync(
                at: photo.fileURL,
                maxPixelSize: 100
            )
            if img == nil {
                loadFailed = true
            } else {
                loadedImage = img
            }
        }
    }

    /// 行背景：选中 > 多选 > hover > 默认
    /// V6.32.1: 多选态用 Surface.selectedStrong — 暗色下 opacity 从 0.16 → 0.22 增强对比
    @Environment(\.colorScheme) private var scheme

    private var rowBackground: some View {
        Group {
            if isActive {
                Color.accentColor
            } else if isInMultiSelect {
                Surface.selectedStrong(for: scheme)
            } else if isHovered {
                Surface.hover
            } else {
                Color.clear
            }
        }
    }

    /// 行文字颜色（选中时变白，否则 primary）
    private var textColor: Color {
        isActive ? .white : .primary
    }

    private func formatDate(_ date: Date) -> String {
        // V6.188.2: 改用 DateFormatters.listDateTime static let cache
        return DateFormatters.listDateTime.string(from: date)
    }
}
