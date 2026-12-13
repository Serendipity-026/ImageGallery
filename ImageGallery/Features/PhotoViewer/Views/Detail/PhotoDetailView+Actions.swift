import AppKit
import SwiftUI

extension PhotoDetailView {
    // MARK: - Actions

    func goPrev() {
        guard viewModel.canPrev else { return }
        // Only the decoded image replacement animates. Animating the shared
        // index also interpolates toolbar and viewport layout, which creates a
        // second movement before the next bitmap is ready.
        viewModel.preparePreviousTransition()
        onPrevious()
    }

    func goNext() {
        guard viewModel.canNext else { return }
        viewModel.prepareNextTransition()
        onNext()
    }

    func selectPhoto(at index: Int) {
        guard photos.indices.contains(index), index != viewModel.currentIndex else { return }
        if index < viewModel.currentIndex {
            viewModel.preparePreviousTransition()
        } else {
            viewModel.prepareNextTransition()
        }
        currentIndex = index
    }

    func performZoomAction(_ action: () -> Void) {
        // Quick Look owns document gestures inside its own view. Ignoring zoom
        // commands here keeps the viewer state from mutating behind a canvas
        // that is not a zoomable photo.
        guard !isDocument, !isPlayableMedia else { return }
        withAnimation(Animations.resolved(Animations.zoomSnap, reduceMotion: reduceMotion)) {
            action()
        }
    }

    func handleDelete() {
        guard let photo = viewModel.currentPhoto else { return }
        onDelete(photo)
    }

    func handleRestore() {
        guard let photo = viewModel.currentPhoto else { return }
        onRestore(photo)
    }

    func toggleSlideshow() {
        // A slideshow is a photo-reading mode; a document's own scrolling and
        // page navigation belong to Quick Look.
        guard !isDocument, !isPlayableMedia, photos.count > 1 else { return }
        isSlideshowPlaying.toggle()
    }

    func toggleFilmstrip() {
        guard PhotoViewerFilmstripAvailability.isEnabled else { return }
        filmstripVisibilityPreference.toggle()
        if !filmstripVisibilityPreference {
            isFilmstripExpanded = false
        }
    }

    var preferredFilmstripDensity: FilmstripDensity {
        FilmstripDensity(rawValue: filmstripDensityRaw) ?? .defaultValue
    }

    var filmstripTransition: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .offset(y: 12)),
            removal: .opacity.combined(with: .offset(y: 8))
        )
    }

    func runSlideshow() async {
        guard isSlideshowPlaying else { return }
        let interval = SlideshowInterval(rawValue: slideshowIntervalRaw) ?? .defaultValue
        while isSlideshowPlaying {
            if Task.isCancelled { return }
            try? await Task.sleep(nanoseconds: interval.nanoseconds)
            if Task.isCancelled || !isSlideshowPlaying { return }
            if viewModel.canNext {
                goNext()
            } else {
                isSlideshowPlaying = false
            }
        }
    }

    /// Esc follows the usual inspector hierarchy: dismiss the temporary
    /// details drawer first, then leave the Viewer only when no drawer is open.
    func dismissInspectorOrViewer() {
        isSlideshowPlaying = false
        if viewModel.isInspectorOpen {
            viewModel.isInspectorOpen = false
        } else {
            onDismiss()
        }
    }

    func handleRating(_ rating: Int) {
        guard let photo = viewModel.currentPhoto else { return }
        onRating(photo, rating)
    }

    /// 在 Finder 中显示原文件
    func handleRevealInFinder() {
        guard let photo = viewModel.currentPhoto else { return }
        NSWorkspace.shared.activateFileViewerSelecting([photo.fileURL])
    }
}

