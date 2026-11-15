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

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private var borderOpacity: Double {
        increaseContrastOverride ? 0.9 : 0.5
    }

    private var borderWidth: CGFloat {
        increaseContrastOverride ? BorderWidth.standard : BorderWidth.hairline
    }

    func body(content: Content) -> some View {
        content
            .background {
                shape.fill(
                    reduceTransparency
                        ? AnyShapeStyle(Color(nsColor: .controlBackgroundColor))
                        : AnyShapeStyle(.regularMaterial)
                )
            }
            .overlay {
                shape.strokeBorder(
                    Color(nsColor: .separatorColor).opacity(borderOpacity),
                    lineWidth: borderWidth
                )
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
