import AppKit

/// A single interaction contract for transient operation feedback.
///
/// Passive confirmations should leave the user in their flow. Results that
/// need a decision (Undo, Reveal, retry guidance) remain until dismissed or
/// replaced, while warnings and errors stay readable and easy to dismiss.
enum OperationFeedbackPolicy {
    /// Results requiring a decision must not expire while hidden in Messages.
    static func requiresAcknowledgment(type: ToastView.ToastType, hasUndoAction: Bool, hasFollowUpAction: Bool) -> Bool {
        hasUndoAction || hasFollowUpAction || isError(type)
    }
    static func duration(
        requested: ToastInfo.Duration,
        type: ToastView.ToastType,
        hasUndoAction: Bool,
        hasFollowUpAction: Bool
    ) -> ToastInfo.Duration {
        if hasUndoAction || hasFollowUpAction || isError(type) {
            return .long
        }
        if isWarning(type) {
            return requested == .short ? .normal : requested
        }
        return requested
    }

    static func isDismissible(
        type: ToastView.ToastType,
        hasUndoAction: Bool,
        hasFollowUpAction: Bool
    ) -> Bool {
        hasUndoAction || hasFollowUpAction || type == .warning || type == .error
    }

    static func announcementPriority(for type: ToastView.ToastType) -> NSAccessibilityPriorityLevel {
        switch type {
        case .error: .high
        case .warning: .medium
        case .info, .success: .low
        @unknown default: .medium
        }
    }

    private static func isError(_ type: ToastView.ToastType) -> Bool {
        if case .error = type { return true }
        return false
    }

    private static func isWarning(_ type: ToastView.ToastType) -> Bool {
        if case .warning = type { return true }
        return false
    }
}
