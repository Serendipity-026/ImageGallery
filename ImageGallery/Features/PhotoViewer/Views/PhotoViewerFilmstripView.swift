//
//  PhotoViewerFilmstripView.swift
//  ImageGallery
//
//  Optional contextual thumbnail strip for the large-photo viewer.
//

import AppKit
import SwiftUI

private let photoViewerFilmstripCoordinateSpace = "photoViewerFilmstrip"

/// A deliberately compact, opt-in filmstrip. It provides local context around
/// the current photo without turning the viewer into a second grid.
struct PhotoViewerFilmstripView: View {
    let photos: [Photo]
    let currentIndex: Int
    let presentation: PhotoViewerFilmstripPresentation
    @Binding var previewIndex: Int?
    let onDismiss: () -> Void
    let onSelect: (Int) -> Void
    @State private var scrollPosition: UUID?
    /// Scroll geometry can change for every trackpad frame. The filmstrip only
    /// renders whether either edge hint is needed, so retain that compact
    /// value rather than invalidating the whole SwiftUI hierarchy for each
    /// fractional offset.
    @State private var edgeHintVisibility = PhotoViewerFilmstripEdgeHintVisibility()
    @State private var isHovering = false
    @State private var viewportSize: CGSize = .zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverEnabled

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: PhotoViewerFilmstripMetrics.itemSpacing) {
                // Iterating the collection's indices avoids allocating an
                // enumerated copy every time hover, preview, or scrolling state
                // changes. The child remains keyed to the photo identity so a
                // replaced snapshot never carries thumbnail state forward.
                ForEach(photos.indices, id: \.self) { index in
                    let photo = photos[index]
                    PhotoViewerFilmstripThumbnail(
                        photo: photo,
                        isSelected: index == currentIndex,
                        isPreviewTarget: index == previewIndex,
                        presentation: presentation,
                        action: { onSelect(index) },
                        onScrubChanged: { drag in
                            updatePreview(from: index, drag: drag)
                        },
                        onScrubEnded: commitPreview
                    )
                    .id(photo.id)
                }
            }
            .scrollTargetLayout()
            .padding(PhotoViewerFilmstripMetrics.contentInset)
        }
        // Use the platform ScrollView for wheel and trackpad input. Aligning
        // its targets to thumbnails avoids landing between two tiny photos.
        .scrollTargetBehavior(.viewAligned)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .scrollPosition(id: $scrollPosition, anchor: .center)
        // The edge hints already signal that more photos are available. Keep
        // the native scroller available while scrolling without letting a
        // permanent track compete with the filmstrip's selection state.
        .scrollIndicators(.automatic, axes: .horizontal)
        .frame(height: presentation.height)
        .frame(maxWidth: presentation.maxWidth)
        .background {
            GeometryReader { proxy in
                Color.clear
                    .onAppear { updateViewportSize(proxy.size) }
                    .onChange(of: proxy.size) { _, newSize in
                        updateViewportSize(newSize)
                    }
            }
        }
        .coordinateSpace(name: photoViewerFilmstripCoordinateSpace)
        .background {
            RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                .fill(filmstripSurfaceStyle)
        }
        .overlay {
            RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                .strokeBorder(
                    Color(nsColor: .separatorColor).opacity(filmstripBorderOpacity),
                    lineWidth: filmstripBorderWidth
                )
        }
        .overlay {
            HStack(spacing: 0) {
                PhotoViewerFilmstripEdgeHint(
                    isLeading: true,
                    isVisible: edgeHintVisibility.canScrollBackward
                )
                Spacer(minLength: 0)
                PhotoViewerFilmstripEdgeHint(
                    isLeading: false,
                    isVisible: edgeHintVisibility.canScrollForward
                )
            }
            .allowsHitTesting(false)
        }
        .overlay(alignment: .topTrailing) {
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(Typography.caption2.weight(.semibold))
                    .frame(width: 22, height: 22)
                    .background {
                        Circle().fill(filmstripControlSurfaceStyle)
                    }
                    .overlay {
                        Circle().strokeBorder(
                            Color(nsColor: .separatorColor).opacity(filmstripBorderOpacity),
                            lineWidth: filmstripBorderWidth
                        )
                    }
            }
            .buttonStyle(.plain)
            .foregroundStyle(Surface.textPrimary)
            .padding(Spacing.xs)
            // Mouse users get a quiet hover affordance. VoiceOver users need
            // the same hide action to remain visible and reachable without a
            // pointer hover.
            .opacity(isHideControlVisible ? 1 : 0)
            .allowsHitTesting(isHideControlVisible)
            .accessibilityHidden(!isHideControlVisible)
            .animation(
                Animations.resolved(Animations.hoverFeedback, reduceMotion: reduceMotion),
                value: isHovering
            )
            .help(Copy.viewerFilmstripHide)
            .accessibilityLabel(Copy.a11yViewerFilmstripHide)
        }
        .overlay(alignment: .topLeading) {
            if let previewIndex {
                Text(Copy.a11yViewerFilmstripPreview(current: previewIndex + 1, total: photos.count))
                    .font(Typography.caption2.weight(.medium))
                    .foregroundStyle(Surface.textPrimary)
                    .padding(.horizontal, Spacing.sm)
                    .padding(.vertical, Spacing.xs)
                    .viewerChromeCapsuleSurface()
                    .padding(Spacing.xs)
                    .transition(.opacity.combined(with: .offset(y: -4)))
                    .accessibilityLabel(
                        Copy.a11yViewerFilmstripPreview(current: previewIndex + 1, total: photos.count)
                    )
            }
        }
        .onAppear {
            scrollPosition = currentPhotoID
        }
        .onChange(of: currentIndex) { _, _ in
            previewIndex = nil
            withAnimation(Animations.resolved(Animations.filmstripLayout, reduceMotion: reduceMotion)) {
                scrollPosition = currentPhotoID
            }
        }
        .onScrollGeometryChange(for: PhotoViewerFilmstripScrollExtent.self) { geometry in
            PhotoViewerFilmstripScrollExtent(
                offset: geometry.contentOffset.x,
                maximumOffset: max(0, geometry.contentSize.width - geometry.containerSize.width)
            )
        } action: { _, newExtent in
            let newVisibility = PhotoViewerFilmstripEdgeHintVisibility(extent: newExtent)
            guard edgeHintVisibility != newVisibility else { return }
            edgeHintVisibility = newVisibility
        }
        .animation(
            Animations.resolved(Animations.filmstripLayout, reduceMotion: reduceMotion),
            value: presentation
        )
        .animation(
            Animations.resolved(Animations.filmstripPreview, reduceMotion: reduceMotion),
            value: previewIndex
        )
        .onHover { isHovering = $0 }
        .onDisappear { previewIndex = nil }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Copy.viewerFilmstrip)
        .accessibilityHint(Copy.viewerFilmstripShortcut)
        .help(Copy.viewerFilmstripExpandHint)
    }

    private var currentPhotoID: UUID? {
        guard photos.indices.contains(currentIndex) else { return nil }
        return photos[currentIndex].id
    }

    private var isHideControlVisible: Bool {
        isHovering || isVoiceOverEnabled
    }

    private var filmstripSurfaceStyle: AnyShapeStyle {
        reduceTransparency
            ? AnyShapeStyle(Color(nsColor: .windowBackgroundColor))
            : AnyShapeStyle(.ultraThinMaterial)
    }

    private var filmstripControlSurfaceStyle: AnyShapeStyle {
        reduceTransparency
            ? AnyShapeStyle(Color(nsColor: .windowBackgroundColor))
            : AnyShapeStyle(.regularMaterial)
    }

    private var filmstripBorderOpacity: Double {
        increaseContrastOverride ? 0.9 : 0.5
    }

    private var filmstripBorderWidth: CGFloat {
        increaseContrastOverride ? BorderWidth.standard : BorderWidth.hairline
    }

    private func updateViewportSize(_ size: CGSize) {
        // Match the viewer's responsive-layout threshold. Sub-point geometry
        // changes do not alter scrub hit testing, but can otherwise invalidate
        // every visible filmstrip thumbnail during a live window resize.
        guard size.width.isFinite, size.height.isFinite,
              size.width > 0, size.height > 0,
              abs(viewportSize.width - size.width) >= 0.5
                || abs(viewportSize.height - size.height) >= 0.5 else { return }
        viewportSize = size
    }

    private func updatePreview(from origin: Int, drag: DragGesture.Value) {
        previewIndex = PhotoViewerFilmstripInteractionPolicy.previewIndex(
            originIndex: origin,
            photoCount: photos.count,
            translationWidth: drag.translation.width,
            thumbnailStride: presentation.thumbnailStride,
            isWithinViewport: viewportBounds.contains(drag.location)
        )
    }

    private func commitPreview(_ drag: DragGesture.Value) {
        guard PhotoViewerFilmstripInteractionPolicy.shouldCommit(
            previewIndex: previewIndex,
            currentIndex: currentIndex,
            isWithinViewport: viewportBounds.contains(drag.location)
        ), let previewIndex else {
            self.previewIndex = nil
            return
        }
        self.previewIndex = nil
        onSelect(previewIndex)
    }

    private var viewportBounds: CGRect {
        CGRect(origin: .zero, size: viewportSize)
    }
}

private struct PhotoViewerFilmstripScrollExtent: Equatable {
    var offset: CGFloat = 0
    var maximumOffset: CGFloat = 0

    var canScrollBackward: Bool { offset > 1 }
    var canScrollForward: Bool { maximumOffset - offset > 1 }
}

private struct PhotoViewerFilmstripEdgeHintVisibility: Equatable {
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
private struct PhotoViewerFilmstripEdgeHint: View {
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

private struct PhotoViewerFilmstripThumbnail: View {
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
                        isPreviewTarget ? Surface.textPrimary : (isSelected ? Color.accentColor : idleBorderColor),
                        lineWidth: isPreviewTarget || isSelected ? 2 : 1
                    )
            }
            .opacity(isPreviewTarget || isSelected ? 1 : (isHovered ? 0.9 : 0.64))
            // Viewer filmstrip selection is conveyed by its border, opacity,
            // and focus elevation. Avoid scaling a dense row of thumbnails:
            // it reads as a mobile-card effect and produces visual jitter
            // while scrubbing quickly with a trackpad.
            .shadow(
                color: isPreviewTarget ? Surface.textPrimary.opacity(0.42) : (isSelected ? Color.accentColor.opacity(0.55) : .clear),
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
            Copy.viewerFilmstripThumbnailHint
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
