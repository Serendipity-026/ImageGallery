//
//  OperationFeedbackPolicy+Accessibility.swift
//  ImageGallery
//
//  AppKit accessibility announcement priority for the feedback policy. Kept in
//  UI so the policy itself stays Foundation-only.
//

import AppKit

extension OperationFeedbackPolicy {
    static func announcementPriority(for type: ToastType) -> NSAccessibilityPriorityLevel {
        switch type {
        case .error: .high
        case .warning: .medium
        case .info, .success: .low
        @unknown default: .medium
        }
    }
}
