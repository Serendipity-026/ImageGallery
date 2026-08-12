import AppKit

/// Posts concise window-scoped status changes without moving keyboard focus.
/// VoiceOver receives the same result that sighted users see in transient UI.
@MainActor
enum AccessibilityAnnouncement {
    static func post(
        _ message: String,
        priority: NSAccessibilityPriorityLevel = .medium,
        window: NSWindow? = NSApp.keyWindow ?? NSApp.mainWindow
    ) {
        guard !message.isEmpty, let window else { return }
        NSAccessibility.post(
            element: window,
            notification: .announcementRequested,
            userInfo: [
                .announcement: message,
                .priority: priority.rawValue,
            ]
        )
    }
}
