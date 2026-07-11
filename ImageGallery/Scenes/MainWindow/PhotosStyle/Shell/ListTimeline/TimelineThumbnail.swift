//
//  TimelineThumbnail.swift
//  ImageGallery
//
//  Thumbnail cell for the main-window timeline presentation.
//

import SwiftUI

// MARK: - TimelineThumbnail

struct TimelineThumbnail: View {
    @Environment(\.colorScheme) private var scheme

    let photo: Photo
    let isInMultiSelect: Bool
    let isActive: Bool

    // V4.38.0: 异步缩略图加载——timeline 滚动时 400px 缩略图主线程解码会卡
    //   仿 PhotoGridView cell 模式（V3.6.26 + V4.4.0 loadFailed 区分）
    //   timeline cell 约 60-120pt——不引入 Shimmer 复杂度，加载中/失败同 fallback
    @State private var loadedImage: NSImage?
    @State private var loadFailed = false

    var body: some View {
        // V3.6.34: 同样 capture @Model 属性到 local（详见 PhotoGridView 同名注释）
        let capturedFileURL = photo.fileURL
        return ZStack(alignment: .topTrailing) {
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
        .frame(maxWidth: .infinity)
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: Radius.sm))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.sm)
                .stroke(Surface.cardBorder, lineWidth: BorderWidth.hairline)  // V3.5.20：微妙边框
        )
        .overlay {
            if isInMultiSelect {
                let strong = Surface.selectedStrong(for: scheme)
                RoundedRectangle(cornerRadius: Radius.sm)
                    .fill(strong)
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
        .overlay {
            RoundedRectangle(cornerRadius: Radius.sm)
                .stroke(
                    isActive ? Color.accentColor : Color.clear,
                    lineWidth: isActive ? 3 : 0
                )
        }
        .scaleEffect(isActive ? 1.02 : 1.0)
        .animation(Animations.standard, value: isActive)
        // V3.6.33: Timeline 视图也支持拖出到 Finder / 侧栏
        // V3.6.34: 同样 capture @Model 属性到 local（详见 PhotoGridView 同名注释）
        .draggable(capturedFileURL)
        // V4.38.0: 异步缩略图加载——photo.id 变化时自动取消旧 task
        //   maxPixelSize 400（timeline cell 足够，最大约 120pt 显示）
        .task(id: photo.id) {
            loadFailed = false
            let img = await ImageLoader.loadImageAsync(
                at: photo.fileURL,
                maxPixelSize: 400
            )
            if img == nil {
                loadFailed = true
            } else {
                loadedImage = img
            }
        }
    }
}
