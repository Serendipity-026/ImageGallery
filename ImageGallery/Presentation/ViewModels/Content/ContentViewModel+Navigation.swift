//
//  ContentViewModel+Navigation.swift
//  ImageGallery
//
//  Sidebar back, forward, and history navigation.
//

import Foundation
import SwiftUI

extension ContentViewModel {

    /// Navigates to the previous sidebar selection and saves the current one for forward navigation.
    func goBack() {
        guard let prev = backStack.popLast() else { return }
        if let current = sidebarSelection {
            forwardStack.append(current)
        }
        isNavigating = true
        sidebarSelection = prev
        isNavigating = false
    }

    /// Navigates to the next sidebar selection saved by back navigation.
    func goForward() {
        guard let next = forwardStack.popLast() else { return }
        if let current = sidebarSelection {
            backStack.append(current)
        }
        isNavigating = true
        sidebarSelection = next
        isNavigating = false
    }

    /// Records user-driven sidebar changes so toolbar back/forward can replay them.
    func pushSidebarHistory(_ oldSelection: SidebarSelection?) {
        if backStack.last != oldSelection {
            // backStack 不爆栈 — 最多 50 个 (够日常用, 防止 memory)
            if backStack.count >= 50 { backStack.removeFirst() }
            backStack.append(oldSelection)
        }
        forwardStack.removeAll()
    }
}
