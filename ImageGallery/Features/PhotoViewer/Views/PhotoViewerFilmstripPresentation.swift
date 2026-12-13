//
//  PhotoViewerFilmstripPresentation.swift
//  ImageGallery
//
//  Shared presentation and interaction rules for the viewer filmstrip.
//

import CoreGraphics
import Foundation

/// The feature is deliberately archived. Keep the implementation and saved
/// preferences intact until the product explicitly re-enables it.
nonisolated enum PhotoViewerFilmstripAvailability {
    static let isEnabled = false
}

/// Keeps all size decisions in one place so density changes cannot leave the
/// scroll stride, hit testing, and visible layout out of sync.
struct PhotoViewerFilmstripPresentation: Equatable {
    let density: FilmstripDensity

    init(preferredDensity: FilmstripDensity, isTemporarilyExpanded: Bool) {
        density = isTemporarilyExpanded ? .comfortable : preferredDensity
    }

    var height: CGFloat {
        density == .comfortable ? 92 : 58
    }

    var maxWidth: CGFloat {
        density == .comfortable ? 820 : 680
    }

    var thumbnailSize: CGSize {
        density == .comfortable
            ? CGSize(width: 82, height: 68)
            : CGSize(width: 54, height: 42)
    }

    var thumbnailStride: CGFloat {
        thumbnailSize.width + PhotoViewerFilmstripMetrics.itemSpacing
    }
}

/// Gesture decisions are deliberately value based. The view owns event
/// delivery, while this policy owns the rules for preview and commit.
enum PhotoViewerFilmstripInteractionPolicy {
    static func previewIndex(
        originIndex: Int,
        photoCount: Int,
        translationWidth: CGFloat,
        thumbnailStride: CGFloat,
        isWithinViewport: Bool
    ) -> Int? {
        guard isWithinViewport, photoCount > 0, thumbnailStride > 0 else { return nil }
        let offset = Int((translationWidth / thumbnailStride).rounded())
        return min(max(originIndex + offset, 0), photoCount - 1)
    }

    static func shouldCommit(previewIndex: Int?, currentIndex: Int, isWithinViewport: Bool) -> Bool {
        isWithinViewport && previewIndex != nil && previewIndex != currentIndex
    }
}

enum PhotoViewerFilmstripMetrics {
    static let contentInset: CGFloat = PhotosChromeRhythm.filmstripSurfaceInset
    static let itemSpacing: CGFloat = 4
    static let edgeHintWidth: CGFloat = 38
    static let previewPixelSize: CGFloat = 256
}
