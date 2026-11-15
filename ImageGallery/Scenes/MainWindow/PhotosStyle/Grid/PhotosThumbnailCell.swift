import AppKit
import SwiftUI

struct PhotosThumbnailCell: View {
    let photo: Photo
    let size: CGFloat
    let cornerRadius: CGFloat
    let selected: Bool
    let showFilename: Bool
    let showRatingBadge: Bool
    let thumbnailCacheQuality: ThumbnailCacheQuality
    let thumbnailRefreshToken: UInt
    let isUnavailable: Bool
    let onDelete: () -> Void
    let onRevealInFinder: () -> Void
    let onRelink: () -> Void

    @State private var image: NSImage?

    var body: some View {
        VStack(spacing: Spacing.xs) {
            ZStack {
                if let image {
                    imageThumbnail(image)
                } else {
                    placeholderThumbnail
                }
            }
            .frame(width: size, height: size)

            if showFilename {
                Text(photo.filename)
                    .font(Typography.caption)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(width: size, alignment: .leading)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: size, alignment: .topLeading)
        .contentShape(Rectangle())
        .contextMenu {
            PhotosThumbnailContextMenu(
                onRevealInFinder: onRevealInFinder,
                onRelink: onRelink,
                showsRelink: isUnavailable,
                onDelete: onDelete
            )
        }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("photoCell-\(photo.id.uuidString)")
        .accessibilityLabel(photo.filename)
        .accessibilityValue(selected ? Copy.accessibilitySelected : Copy.accessibilityUnselected)
        .accessibilityHint(accessibilityHint)
        .task(id: loadKey) {
            image = ThumbnailCache.shared.bestAvailablePreview(
                url: photo.fileURL,
                targetPixelSize: loadKey.maxPixelSize
            )
            let loadedImage = await ImageLoader.loadImageAsync(
                at: photo.fileURL,
                maxPixelSize: loadKey.maxPixelSize
            )
            guard !Task.isCancelled else { return }
            if let loadedImage { image = loadedImage }
        }
    }

    private var loadKey: ThumbnailLoadKey {
        ThumbnailLoadKey(
            photoID: photo.id,
            sourceURL: photo.fileURL,
            maxPixelSize: ThumbnailRenderConfiguration.cachePixelSize(quality: thumbnailCacheQuality),
            refreshToken: thumbnailRefreshToken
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
                if isUnavailable {
                    unavailableBadge
                        .padding(LayoutMetrics.thumbnailBadgeInset)
                } else if showRatingBadge, photo.isFavorite || photo.rating > 0 {
                    metadataBadge
                        .padding(LayoutMetrics.thumbnailBadgeInset)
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
            if isUnavailable {
                unavailableBadge
                    .padding(LayoutMetrics.thumbnailBadgeInset)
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

    private var metadataBadge: some View {
        HStack(spacing: 2) {
            if photo.isFavorite {
                Image(systemName: "heart.fill")
            }
            if photo.rating > 0 {
                Image(systemName: "star.fill")
                if photo.rating > 1 {
                    Text("\(photo.rating)")
                }
            }
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(.white)
        .padding(.horizontal, 5)
        .padding(.vertical, 3)
        .background(.black.opacity(0.55), in: Capsule())
    }

    private var accessibilityHint: String {
        let availability = isUnavailable ? Copy.a11yPhotoUnavailable + "，" : ""
        return "\(photo.width) × \(photo.height)，\(availability)\(Copy.a11yThumbnailCellHint)"
    }

    private var unavailableBadge: some View {
        Image(systemName: "exclamationmark.triangle.fill")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .padding(5)
            .background(.orange.opacity(0.9), in: Circle())
            .accessibilityLabel(Copy.a11yPhotoUnavailable)
    }
}

private struct ThumbnailLoadKey: Hashable {
    let photoID: UUID
    let sourceURL: URL
    let maxPixelSize: CGFloat
    let refreshToken: UInt
}
