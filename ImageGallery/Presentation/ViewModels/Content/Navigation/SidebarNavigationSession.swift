//
//  SidebarNavigationSession.swift
//  ImageGallery
//
//  Non-observable navigation history owned by one main window.
//

@MainActor
final class SidebarNavigationSession {
    static let historyLimit = 50

    var backStack: [SidebarSelection?] = []
    var forwardStack: [SidebarSelection?] = []
    var isNavigating = false
    var pendingLaunchRestoredSelection: SidebarSelection?
}
