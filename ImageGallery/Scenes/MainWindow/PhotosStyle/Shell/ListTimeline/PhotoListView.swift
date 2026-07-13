//
//  PhotoListView.swift
//  ImageGallery
//
//  Photos-style list presentation for the main window.
//

import Foundation
import SwiftUI

// MARK: - List view

struct PhotoListView: View {
    let photos: [Photo]
    let selection: SelectionState
    let searchText: String
    let onTap: (Photo) -> Void
    let onDoubleTap: (Photo) -> Void

    var body: some View {
        // Use a custom stack instead of List so the row spacing and selection chrome
        // stay close to Photos.app's compact presentation.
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

// MARK: - List row

struct PhotoListRow: View {
    let photo: Photo
    let isInMultiSelect: Bool
    let isActive: Bool
    let searchText: String

    @State private var isHovered = false
    @State private var loadedImage: NSImage?
    @State private var loadFailed = false

    var body: some View {
        // Capture the SwiftData-backed URL before async/drag modifiers use it.
        let capturedFileURL = photo.fileURL
        return HStack(spacing: Spacing.md) {
            ZStack(alignment: .topTrailing) {
                if let nsImage = loadedImage {
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else if loadFailed {
                    RoundedRectangle(cornerRadius: Radius.sm)
                        .fill(Palette.cellEmpty)
                        .overlay {
                            Image(systemName: "exclamationmark.triangle")
                                .foregroundStyle(.secondary)
                                .font(Typography.body)
                        }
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
                    .stroke(Surface.cardBorder, lineWidth: BorderWidth.hairline)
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

            HStack(spacing: Spacing.xs) {
                HighlightedText(text: photo.filename, query: searchText)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(textColor)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if photo.width > 0 && photo.height > 0 {
                Text(Copy.imageDimensions(width: photo.width, height: photo.height))
                    .font(Typography.captionMono)
                    .foregroundStyle(textColor.opacity(0.7))
                    .frame(width: 100, alignment: .trailing)
            }

            Text(FileSizeFormatter.format(photo.fileSize))
                .font(Typography.captionMono)
                .foregroundStyle(textColor.opacity(0.7))
                .frame(width: 70, alignment: .trailing)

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
        .draggable(capturedFileURL)
        // Load a small thumbnail asynchronously; SwiftUI cancels the old task when
        // the row is reused for a different photo.
        .task(id: photo.id) {
            loadFailed = false
            loadedImage = nil
            let img = await ImageLoader.loadImageAsync(
                at: photo.fileURL,
                maxPixelSize: 100
            )
            guard !Task.isCancelled else { return }
            if img == nil {
                loadFailed = true
            } else {
                loadedImage = img
            }
        }
    }

    /// Row background priority: active selection, multi-selection, hover, default.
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

    private var textColor: Color {
        isActive ? .white : .primary
    }

    private func formatDate(_ date: Date) -> String {
        return DateFormatters.listDateTime.string(from: date)
    }
}
