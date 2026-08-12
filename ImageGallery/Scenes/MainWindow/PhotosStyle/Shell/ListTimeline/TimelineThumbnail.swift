//
//  TimelineThumbnail.swift
//  ImageGallery
//
//  Thumbnail cell for the main-window timeline presentation.
//

import SwiftUI

// MARK: - TimelineThumbnail

struct TimelineThumbnail: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let photo: Photo
    let isInMultiSelect: Bool
    let isActive: Bool
    let onSelect: () -> Void
    let onOpen: () -> Void

    @State private var loadedImage: NSImage?
    @State private var loadFailed = false
    @FocusState private var isKeyboardFocused: Bool

    var body: some View {
        let visualState = TimelineThumbnailVisualState(
            isSelected: isInMultiSelect,
            isFocused: isActive || isKeyboardFocused,
            prefersIncreasedContrast: increaseContrastOverride
        )
        // Capture the SwiftData-backed URL before async/drag modifiers use it.
        let capturedFileURL = photo.fileURL
        return Button(action: onSelect) {
            ZStack(alignment: .topTrailing) {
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
        }
        .buttonStyle(.plain)
        .focusable()
        .focused($isKeyboardFocused)
        .frame(maxWidth: .infinity)
        .aspectRatio(1, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: Radius.sm))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.sm)
                .stroke(Surface.cardBorder, lineWidth: BorderWidth.hairline)
        )
        .overlay {
            if visualState.showsSelectionBadge {
                Image(systemName: IconNames.checkmarkCircleFill)
                    .font(Typography.body)
                    .foregroundStyle(.white, Color.accentColor)
                    .symbolRenderingMode(.palette)
                    .shadow(color: .black.opacity(0.28), radius: 1, y: 1)
                    .padding(Spacing.xxs)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: Radius.sm)
                .stroke(
                    visualState.showsFocusRing ? Color(nsColor: .keyboardFocusIndicatorColor) : Color.clear,
                    lineWidth: visualState.focusBorderWidth
                )
        }
        .animation(
            Animations.resolved(Animations.selectionFeedback, reduceMotion: reduceMotion),
            value: visualState
        )
        .simultaneousGesture(TapGesture(count: 2).onEnded(onOpen))
        .onChange(of: isKeyboardFocused) { _, focused in
            if focused, !isActive { onSelect() }
        }
        .onKeyPress(.return) {
            onOpen()
            return .handled
        }
        .draggable(capturedFileURL)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("timelinePhoto-\(photo.id.uuidString)")
        .accessibilityLabel(
            Copy.accessibilityPhotoLabel(
                photo.filename,
                rating: photo.rating,
                selected: isInMultiSelect
            )
        )
        .accessibilityValue(isActive ? Copy.a11yPhotoKeyboardFocused : "")
        .accessibilityHint(Copy.a11yOpenPhotoHint)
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

/// Timeline thumbnails use the same non-destructive state vocabulary as the
/// native grid: a checkmark communicates selection, while a separate system
/// focus ring communicates the keyboard/current item. Neither state dims or
/// scales the photo content.
nonisolated struct TimelineThumbnailVisualState: Equatable, Sendable {
    let isSelected: Bool
    let isFocused: Bool
    let prefersIncreasedContrast: Bool

    var showsSelectionBadge: Bool { isSelected }
    var showsFocusRing: Bool { isFocused }
    var focusBorderWidth: CGFloat {
        guard isFocused else { return 0 }
        return prefersIncreasedContrast ? 4 : 3
    }
}
