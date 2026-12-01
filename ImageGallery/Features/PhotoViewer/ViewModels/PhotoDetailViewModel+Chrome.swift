//
//  PhotoDetailViewModel+Chrome.swift
//  ImageGallery
//
//  Navigation transition direction, inspector, and bottom-chrome state.
//


import SwiftUI

// MARK: - Navigation
extension PhotoDetailViewModel {
    /// 上一张。
    func preparePreviousTransition() {
        // Previous content enters from the leading edge while the current
        // photo leaves toward the trailing edge.
        initialAppear = false
        navTransitionEdge = .leading
        navTransitionRemovalEdge = .trailing
        neighborPrefetchDirection = -1
    }

    /// 下一张。
    func prepareNextTransition() {
        // Next content enters from the trailing edge while the current photo
        // leaves toward the leading edge.
        initialAppear = false
        navTransitionEdge = .trailing
        navTransitionRemovalEdge = .leading
        neighborPrefetchDirection = 1
    }

    /// A relink refreshes the pixels for the same photo; it is not spatial
    /// navigation. Fade the replacement so it does not inherit the previous
    /// next/previous slide direction.
    func prepareSourceRefreshTransition() {
        initialAppear = true
    }
}

// MARK: - Chrome
extension PhotoDetailViewModel {
    /// Inspector toggle
    func toggleInspector() {
        isInspectorOpen.toggle()
    }

    /// Inspector open
    func openInspector() {
        isInspectorOpen = true
    }

    /// Shows the counter briefly after navigation, cancelling the previous hide task.
    func revealBottomChromeTemporarily() {
        bottomChromeTask?.cancel()
        isBottomVisible = true
        bottomChromeTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard !Task.isCancelled, let self, !self.isBottomVisibleDueToHover else { return }
            self.isBottomVisible = false
        }
    }

    func cancelBottomChromeTask() {
        bottomChromeTask?.cancel()
        bottomChromeTask = nil
    }
}
