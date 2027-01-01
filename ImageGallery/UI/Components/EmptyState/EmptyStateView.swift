//
//  EmptyStateView.swift
//  ImageGallery
//
//  Shared empty-state component with optional CTA actions.
//

import SwiftUI

struct EmptyStateView: View {
    // swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 () -> Void callback, Swift 6 mode 不允许 closure 默认 Sendable
    /// Optional CTA action shown as a button.
    // Sync discipline: immutable action value invoked by SwiftUI on the main actor.
    struct Action: @unchecked Sendable {
        let label: String
        var systemImage: String? = nil
        let onTap: () -> Void
    }

    let icon: String
    let title: String
    var subtitle: String? = nil
    /// 主操作（borderedProminent + 大尺寸）
    var primaryAction: Action? = nil
    /// 次要操作（bordered + 中尺寸）
    var secondaryAction: Action? = nil
    /// Uses the app icon in native style when available; falls back to the SF Symbol.
    var showAppIcon: Bool = false

    var body: some View { nativeBody }

    /// Optional keyboard shortcut for the primary CTA.
    var primaryActionShortcut: KeyboardShortcut? = nil

}
