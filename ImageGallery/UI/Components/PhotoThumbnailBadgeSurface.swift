//
//  PhotoThumbnailBadgeSurface.swift
//  ImageGallery
//
//  Shared surface for compact status badges over photo thumbnails.
//

import SwiftUI

/// Keeps thumbnail badges legible on photographs without asking every caller
/// to recreate the material, opaque accessibility fallback, and border rules.
struct PhotoThumbnailBadgeSurface<BadgeShape: InsettableShape>: ViewModifier {
    let shape: BadgeShape

    private var preferences = OverlayPreferences()

    init(shape: BadgeShape) {
        self.shape = shape
    }

    func body(content: Content) -> some View {
        let style = preferences.rendering
        content
            .background { shape.fill(style.fill(.regularMaterial)) }
            .overlay {
                shape.strokeBorder(style.border, lineWidth: style.lineWidth)
                    .allowsHitTesting(false)
            }
    }
}

extension View {
    /// Applies the common native surface for a concise photo-overlay badge.
    func photoThumbnailBadgeSurface<BadgeShape: InsettableShape>(
        _ shape: BadgeShape
    ) -> some View {
        modifier(PhotoThumbnailBadgeSurface(shape: shape))
    }
}
