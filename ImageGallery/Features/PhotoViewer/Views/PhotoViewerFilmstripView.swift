//
//  PhotoViewerFilmstripView.swift
//  ImageGallery
//
//  Optional contextual thumbnail strip for the large-photo viewer.
//

import AppKit
import SwiftUI

let photoViewerFilmstripCoordinateSpace = "photoViewerFilmstrip"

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
    private var preferences = OverlayPreferences()
    @Environment(\.accessibilityVoiceOverEnabled) private var isVoiceOverEnabled

    init(
        photos: [Photo],
        currentIndex: Int,
        presentation: PhotoViewerFilmstripPresentation,
        previewIndex: Binding<Int?>,
        onDismiss: @escaping () -> Void,
        onSelect: @escaping (Int) -> Void
    ) {
        self.photos = photos
        self.currentIndex = currentIndex
        self.presentation = presentation
        self._previewIndex = previewIndex
        self.onDismiss = onDismiss
        self.onSelect = onSelect
    }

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
                .fill(preferences.rendering.fill(.ultraThinMaterial))
        }
        .overlay {
            RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                .strokeBorder(
                    preferences.rendering.border,
                    lineWidth: preferences.rendering.lineWidth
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
                        Circle().fill(preferences.rendering.fill(.regularMaterial))
                    }
                    .overlay {
                        Circle().strokeBorder(
                            preferences.rendering.border,
                            lineWidth: preferences.rendering.lineWidth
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
            .help(Copy.Accessibility.viewerFilmstripHide)
            .accessibilityLabel(Copy.Accessibility.a11yViewerFilmstripHide)
        }
        .overlay(alignment: .topLeading) {
            if let previewIndex {
                Text(Copy.Accessibility.a11yViewerFilmstripPreview(current: previewIndex + 1, total: photos.count))
                    .font(Typography.caption2.weight(.medium))
                    .foregroundStyle(Surface.textPrimary)
                    .padding(.horizontal, Spacing.sm)
                    .padding(.vertical, Spacing.xs)
                    .viewerChromeCapsuleSurface()
                    .padding(Spacing.xs)
                    .transition(.opacity.combined(with: .offset(y: -4)))
                    .accessibilityLabel(
                        Copy.Accessibility.a11yViewerFilmstripPreview(current: previewIndex + 1, total: photos.count)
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
        .accessibilityLabel(Copy.Accessibility.viewerFilmstrip)
        .accessibilityIdentifier("viewerFilmstrip")
        .accessibilityHint(Copy.Accessibility.viewerFilmstripShortcut)
        .help(Copy.Accessibility.viewerFilmstripExpandHint)
    }

    private var currentPhotoID: UUID? {
        guard photos.indices.contains(currentIndex) else { return nil }
        return photos[currentIndex].id
    }

    private var isHideControlVisible: Bool {
        isHovering || isVoiceOverEnabled
    }

    private func updateViewportSize(_ size: CGSize) {
        // Match the viewer's responsive-layout threshold. Sub-point geometry
        // changes do not alter scrub hit testing, but can otherwise invalidate
        // every visible filmstrip thumbnail during a live window resize.
        guard size.width.isFinite, size.height.isFinite,
            size.width > 0, size.height > 0,
            abs(viewportSize.width - size.width) >= 0.5
                || abs(viewportSize.height - size.height) >= 0.5
        else { return }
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
        guard
            PhotoViewerFilmstripInteractionPolicy.shouldCommit(
                previewIndex: previewIndex,
                currentIndex: currentIndex,
                isWithinViewport: viewportBounds.contains(drag.location)
            ), let previewIndex
        else {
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
