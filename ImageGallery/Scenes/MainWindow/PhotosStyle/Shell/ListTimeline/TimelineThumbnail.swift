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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let photo: Photo
    let isInMultiSelect: Bool
    let isActive: Bool

    @State private var loadedImage: NSImage?
    @State private var loadFailed = false

    var body: some View {
        // Capture the SwiftData-backed URL before async/drag modifiers use it.
        let capturedFileURL = photo.fileURL
        return ZStack(alignment: .topTrailing) {
            if let nsImage = loadedImage {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else if loadFailed {
                RoundedRectangle(cornerRadius: Radius.sm)
                    .fill(Surface.thumbnailPlaceholder)
                    .overlay {
                        Image(systemName: "exclamationmark.triangle")
                            .foregroundStyle(.secondary)
                            .font(Typography.body)
                    }
            } else {
                RoundedRectangle(cornerRadius: Radius.sm)
                    .fill(Surface.thumbnailPlaceholder)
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
                .stroke(Surface.cardBorder, lineWidth: BorderWidth.hairline)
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
        .animation(reduceMotion ? nil : Animations.standard, value: isActive)
        .draggable(capturedFileURL)
        // Load timeline thumbnails asynchronously; SwiftUI cancels stale loads
        // when the cell is reused for another photo.
        .task(id: photo.id) {
            loadFailed = false
            loadedImage = nil
            let img = await ImageLoader.loadImageAsync(
                at: photo.fileURL,
                maxPixelSize: 400
            )
            guard !Task.isCancelled else { return }
            if img == nil {
                loadFailed = true
            } else {
                loadedImage = img
            }
        }
    }
}
