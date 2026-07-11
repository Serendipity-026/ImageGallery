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
        let thumbnailShape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)

        ZStack {
            thumbnailShape
                .fill(Color(nsColor: .controlBackgroundColor))

            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: size, height: size)
                    .clipShape(thumbnailShape)
            } else {
                Image(systemName: "photo")
                    .font(.system(size: min(34, size * 0.26)))
                    .foregroundStyle(.tertiary)
            }

            if selected {
                RoundedRectangle(cornerRadius: cornerRadius + 1, style: .continuous)
                    .stroke(Color.accentColor, lineWidth: 3)
                    .padding(1.5)
            }

            if photo.isFavoriteComputed || photo.rating > 0 {
                VStack {
                    HStack {
                        Spacer()
                        ratingBadge
                    }
                    Spacer()
                }
                .padding(6)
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
        .accessibilityHint("\(photo.width) × \(photo.height)")
        .task(id: photo.id) {
            image = await ImageLoader.loadImageAsync(
                at: photo.fileURL,
                maxPixelSize: max(size * 2, 256),
                useAsync: useAsyncThumbnail
            )
        }
        .onChange(of: size) { _, newSize in
            Task {
                image = await ImageLoader.loadImageAsync(
                    at: photo.fileURL,
                    maxPixelSize: max(newSize * 2, 256),
                    useAsync: useAsyncThumbnail
                )
            }
        }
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
