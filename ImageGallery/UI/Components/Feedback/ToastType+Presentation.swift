//
//  ToastType+Presentation.swift
//  ImageGallery
//
//  SwiftUI color and surface-tone mappings for the feedback severity model.
//

import SwiftUI

extension ToastType {
    var tint: Color {
        switch self {
        case .info: return Surface.activeControl
        case .success: return Surface.success
        case .error: return Surface.error
        case .warning: return Surface.warningOrange
        // Unknown future values use the neutral accent tint.
        @unknown default: return Surface.activeControl
        }
    }

    /// Errors need a small surface-level distinction in addition to a
    /// red symbol. On a visually dense photo canvas, color on the icon
    /// alone is too easy to miss; information and success remain quiet.
    var feedbackSurfaceTone: FeedbackSurfaceTone {
        switch self {
        case .error:
            return .critical
        case .info, .success, .warning:
            return .neutral
        @unknown default:
            return .critical
        }
    }
}
