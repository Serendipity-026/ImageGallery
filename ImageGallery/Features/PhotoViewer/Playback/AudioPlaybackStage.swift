import SwiftUI

struct AudioPlaybackStage: View {
    let photoID: UUID
    let url: URL
    let title: String
    @Environment(PhotoViewerTransitionState.self) private var transition: PhotoViewerTransitionState?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rendition: NSImage?

    private var cover: NSImage? {
        if let rendition { return rendition }
        if let source = transition?.source, source.photoID == photoID { return source.image }
        return nil
    }

    var body: some View {
        GeometryReader { proxy in
            let size = max(1, min(268, proxy.size.width * 0.78, proxy.size.height - 98))
            VStack(spacing: Spacing.lg) {
                if let cover, size > 48 {
                    Image(nsImage: cover)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: Radius.floating))
                        .background {
                            GeometryReader { artwork in
                                let frame = artwork.frame(in: .global)
                                Color.clear.onChange(of: frame, initial: true) {
                                    guard frame.width > 1, frame.height > 1 else { return }
                                    transition?.publishDestination(frame, image: cover, photoID: photoID)
                                }
                            }
                        }
                        .frame(width: size, height: size)
                        .accessibilityIdentifier("audioCover")
                        .transition(.opacity)
                }
                VStack(spacing: Spacing.xs) {
                    Text(verbatim: title)
                        .font(Typography.panelHeading)
                        .lineLimit(2)
                        .truncationMode(.middle)
                        .multilineTextAlignment(.center)
                        .help(title)
                    if let cover, let artist = AudioThumbnailGenerator.details(of: cover)?.artist, !artist.isEmpty {
                        Text(verbatim: artist)
                            .font(Typography.body)
                            .foregroundStyle(Surface.textSecondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: min(proxy.size.width, 480))
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(Animations.resolved(Animations.imageReveal, reduceMotion: reduceMotion), value: cover != nil)
        }
        .task(id: url) {
            rendition = ThumbnailCache.shared.bestAvailablePreview(url: url, targetPixelSize: 1024)
            if rendition == nil || (rendition?.size.width ?? 0) < 512 {
                let loaded = await AudioThumbnailGenerator.image(at: url, maxPixelSize: 640)
                if !Task.isCancelled, let loaded { rendition = loaded }
            }
        }
    }
}
