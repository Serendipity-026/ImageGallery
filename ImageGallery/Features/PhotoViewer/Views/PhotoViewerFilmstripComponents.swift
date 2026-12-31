//
//  PhotoViewerFilmstripComponents.swift
//  ImageGallery
//
//  Supporting models and subviews for the viewer filmstrip: scroll extent,
//  edge hints and thumbnail cells. The strip itself lives in
//  PhotoViewerFilmstripView.swift.
//

import AppKit
import SwiftUI

struct PhotoViewerFilmstripScrollExtent: Equatable {
    var offset: CGFloat = 0
    var maximumOffset: CGFloat = 0

    var canScrollBackward: Bool { offset > 1 }
    var canScrollForward: Bool { maximumOffset - offset > 1 }
}

struct PhotoViewerFilmstripEdgeHintVisibility: Equatable {
    let canScrollBackward: Bool
    let canScrollForward: Bool

    init(
        canScrollBackward: Bool = false,
        canScrollForward: Bool = false
    ) {
        self.canScrollBackward = canScrollBackward
        self.canScrollForward = canScrollForward
    }

    init(extent: PhotoViewerFilmstripScrollExtent) {
        self.init(
            canScrollBackward: extent.canScrollBackward,
            canScrollForward: extent.canScrollForward
        )
    }
}

/// A decorative affordance only: the system ScrollView remains responsible
/// for wheel, trackpad, and keyboard scrolling.
struct PhotoViewerFilmstripEdgeHint: View {
    let isLeading: Bool
    let isVisible: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// These are decorative hints in the default presentation. When macOS
    /// requests increased contrast, make the available overflow direction
    /// reliably distinguishable from a bright thumbnail at the strip edge.
    private var gradientOpacity: Double {
        increaseContrastOverride ? 0.64 : 0.32
    }

    private var chevronOpacity: Double {
        increaseContrastOverride ? 0.96 : 0.72
    }

    var body: some View {
        LinearGradient(
            colors: isLeading
                ? [.black.opacity(gradientOpacity), .clear]
                : [.clear, .black.opacity(gradientOpacity)],
            startPoint: .leading,
            endPoint: .trailing
        )
        .frame(width: PhotoViewerFilmstripMetrics.edgeHintWidth)
        .overlay(alignment: isLeading ? .leading : .trailing) {
            Image(systemName: isLeading ? "chevron.left" : "chevron.right")
                .font(Typography.caption2.weight(.semibold))
                .foregroundStyle(.white.opacity(chevronOpacity))
                .padding(.horizontal, Spacing.xsPlus)
        }
        .opacity(isVisible ? 1 : 0)
        .animation(
            Animations.resolved(Animations.filmstripEdgeHint, reduceMotion: reduceMotion),
            value: isVisible
        )
        .accessibilityHidden(true)
    }
}

struct PhotoViewerFilmstripThumbnail: View {
    let photo: Photo
    let isSelected: Bool
    let isPreviewTarget: Bool
    let presentation: PhotoViewerFilmstripPresentation
    let action: () -> Void
    let onScrubChanged: (DragGesture.Value) -> Void
    let onScrubEnded: (DragGesture.Value) -> Void
    @State private var image: NSImage?
    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var fallbackSurfaceOpacity: Double {
        increaseContrastOverride ? 0.48 : 0.24
    }

    private var idleBorderColor: Color {
        .white.opacity(increaseContrastOverride ? 0.65 : 0.16)
    }

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
                    .fill(.black.opacity(fallbackSurfaceOpacity))

                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .interpolation(.medium)
                        .aspectRatio(contentMode: .fill)
                        .clipped()
                } else {
                    ProgressView()
                        .controlSize(.mini)
                }
            }
            .frame(
                width: presentation.thumbnailSize.width,
                height: presentation.thumbnailSize.height
            )
            .clipShape(RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
            .overlay {
                    RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
                    .strokeBorder(
                        isPreviewTarget ? Surface.textPrimary : (isSelected ? Surface.activeControl : idleBorderColor),
                        lineWidth: isPreviewTarget || isSelected ? 2 : 1
                    )
            }
            .opacity(isPreviewTarget || isSelected ? 1 : (isHovered ? 0.9 : 0.64))
            // Viewer filmstrip selection is conveyed by its border, opacity,
            // and focus elevation. Avoid scaling a dense row of thumbnails:
            // it reads as a mobile-card effect and produces visual jitter
            // while scrubbing quickly with a trackpad.
            .shadow(
                color: isPreviewTarget ? Surface.textPrimary.opacity(0.42) : (isSelected ? Surface.activeControl.opacity(0.55) : .clear),
                radius: isPreviewTarget || isSelected ? 5 : 0
            )
            .zIndex(isPreviewTarget || isSelected ? 1 : 0)
            .animation(
                Animations.resolved(Animations.filmstripPreview, reduceMotion: reduceMotion),
                value: isSelected
            )
            .animation(
                Animations.resolved(Animations.filmstripPreview, reduceMotion: reduceMotion),
                value: isPreviewTarget
            )
            .animation(
                Animations.resolved(Animations.hoverFeedback, reduceMotion: reduceMotion),
                value: isHovered
            )
        }
        .buttonStyle(.plain)
        .highPriorityGesture(
            DragGesture(minimumDistance: 4, coordinateSpace: .named(photoViewerFilmstripCoordinateSpace))
                .onChanged(onScrubChanged)
                .onEnded(onScrubEnded)
        )
        .onHover { isHovered = $0 }
        .help(photo.filename)
        .accessibilityLabel(photo.filename)
        .accessibilityHint(
            Copy.Accessibility.viewerFilmstripThumbnailHint
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        // A stable photo ID is not enough here: a rename, relink, or repair
        // can keep the same record while changing its source URL. Clear the
        // previous bitmap before the replacement load so a recycled thumbnail
        // never briefly represents an old file.
        .task(id: photo.fileURL) {
            image = nil
            let pixelSize = PhotoViewerFilmstripMetrics.previewPixelSize
            if LibraryMediaKind.candidate(for: photo.fileURL) == .document {
                let thumbnail = await DocumentThumbnailGenerator.image(
                    at: photo.fileURL,
                    maxPixelSize: pixelSize
                )
                guard !Task.isCancelled else { return }
                image = thumbnail
                return
            }
            let loadedImage = await ImageLoader.loadImageAsync(
                at: photo.fileURL,
                maxPixelSize: pixelSize,
                priority: .prefetch
            )
            guard !Task.isCancelled else { return }
            image = loadedImage
        }
    }
}
