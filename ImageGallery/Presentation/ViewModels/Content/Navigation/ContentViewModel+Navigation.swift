//
//  ContentViewModel+Navigation.swift
//  ImageGallery
//
//  Sidebar back, forward, and history navigation.
//

import Foundation
import SwiftUI

extension ContentViewModel {

    /// Applies launch restoration and marks its deferred SwiftUI onChange as
    /// programmatic so it does not become a Back-history entry.
    func applyLaunchRestoredSelection(_ selection: SidebarSelection) {
        guard sidebarSelection != selection else { return }
        navigationSession.pendingLaunchRestoredSelection = selection
        sidebarSelection = selection
    }

    /// Returns false exactly once for the matching launch-restoration change.
    /// Any different change consumes the marker and remains user navigation.
    func shouldRecordSidebarHistoryChange(_ selection: SidebarSelection?) -> Bool {
        defer { navigationSession.pendingLaunchRestoredSelection = nil }
        return navigationSession.pendingLaunchRestoredSelection != selection
    }

    /// Navigates to the previous sidebar selection and saves the current one for forward navigation.
    func goBack() {
        guard let prev = navigationSession.backStack.popLast() else { return }
        if let current = sidebarSelection {
            navigationSession.forwardStack.append(current)
        }
        navigationSession.isNavigating = true
        sidebarSelection = prev
        navigationSession.isNavigating = false
    }

    /// Navigates to the next sidebar selection saved by back navigation.
    func goForward() {
        guard let next = navigationSession.forwardStack.popLast() else { return }
        if let current = sidebarSelection {
            navigationSession.backStack.append(current)
        }
        navigationSession.isNavigating = true
        sidebarSelection = next
        navigationSession.isNavigating = false
    }

    /// Records user-driven sidebar changes so toolbar back/forward can replay them.
    func pushSidebarHistory(_ oldSelection: SidebarSelection?) {
        if navigationSession.backStack.last != oldSelection {
            // Cap backStack at 50 entries to bound memory; plenty for everyday navigation.
            if navigationSession.backStack.count >= SidebarNavigationSession.historyLimit {
                navigationSession.backStack.removeFirst()
            }
            navigationSession.backStack.append(oldSelection)
        }
        navigationSession.forwardStack.removeAll()
    }
}
