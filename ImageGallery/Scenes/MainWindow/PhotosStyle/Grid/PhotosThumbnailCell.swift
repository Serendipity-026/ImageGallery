import AppKit
import SwiftUI

struct PhotosThumbnailCell: View {
    let photo: Photo
    let size: CGFloat
    let cornerRadius: CGFloat
    let selected: Bool
    let useAsyncThumbnail: Bool
    let onDelete: () -> Void
    let onRevealInFinder: () -> Void

    @State private var image: NSImage?

    var body: some View {
        ZStack {
            if let image {
                imageThumbnail(image)
            } else {
                placeholderThumbnail
            }
        }
        .frame(width: size, height: size)
        .contentShape(Rectangle())
        .contextMenu {
            PhotosThumbnailContextMenu(
                onRevealInFinder: onRevealInFinder,
                onDelete: onDelete
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(photo.filename)
        .accessibilityValue(selected ? Copy.accessibilitySelected : Copy.accessibilityUnselected)
        .accessibilityHint("\(photo.width) × \(photo.height)，\(Copy.a11yThumbnailCellHint)")
        .task(id: loadKey) {
            image = nil
            let loadedImage = await ImageLoader.loadImageAsync(
                at: photo.fileURL,
                maxPixelSize: loadKey.maxPixelSize,
                useAsync: useAsyncThumbnail
            )
            guard !Task.isCancelled else { return }
            image = loadedImage
        }
    }

    private var loadKey: ThumbnailLoadKey {
        ThumbnailLoadKey(
            photoID: photo.id,
            maxPixelSize: max(size * 2, 256),
            useAsyncThumbnail: useAsyncThumbnail
        )
    }

    private func imageThumbnail(_ image: NSImage) -> some View {
        let fittedSize = fittedThumbnailSize(for: image.size)
        let thumbnailShape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        return Image(nsImage: image)
            .resizable()
            .scaledToFill()
            .frame(width: fittedSize.width, height: fittedSize.height)
            .clipShape(thumbnailShape)
            .overlay {
                if selected {
                    thumbnailShape
                        .strokeBorder(Color.accentColor, lineWidth: 3)
                }
            }
            .overlay(alignment: .topTrailing) {
                if photo.isFavoriteComputed || photo.rating > 0 {
                    ratingBadge
                        .padding(6)
                }
            }
            .shadow(color: .black.opacity(0.08), radius: 1, x: 0, y: 0.5)
    }

    private var placeholderThumbnail: some View {
        let thumbnailShape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        return ZStack {
            thumbnailShape
                .fill(Color(nsColor: .controlBackgroundColor))

            Image(systemName: "photo")
                .font(.system(size: min(34, size * 0.26)))
                .foregroundStyle(.tertiary)
        }
        .frame(width: size, height: size)
        .overlay {
            if selected {
                thumbnailShape
                    .strokeBorder(Color.accentColor, lineWidth: 3)
            }
        }
    }

    private func fittedThumbnailSize(for imageSize: CGSize) -> CGSize {
        let sourceWidth = max(1, imageSize.width)
        let sourceHeight = max(1, imageSize.height)
        let scale = min(size / sourceWidth, size / sourceHeight)

        return CGSize(
            width: floor(sourceWidth * scale),
            height: floor(sourceHeight * scale)
        )
    }

    private var ratingBadge: some View {
        HStack(spacing: 2) {
            Image(systemName: "star.fill")
            if photo.rating > 1 {
                Text("\(photo.rating)")
            }
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(.white)
        .padding(.horizontal, 5)
        .padding(.vertical, 3)
        .background(.black.opacity(0.55), in: Capsule())
    }
}

private struct ThumbnailLoadKey: Hashable {
    let photoID: UUID
    let maxPixelSize: CGFloat
    let useAsyncThumbnail: Bool
}
