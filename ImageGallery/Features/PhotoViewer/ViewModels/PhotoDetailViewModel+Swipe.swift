//
//  PhotoDetailViewModel+Swipe.swift
//  ImageGallery
//
//  Trackpad two-finger swipe navigation.
//


import AppKit
import Foundation

// MARK: - Trackpad Swipe
extension PhotoDetailViewModel {
    /// 设置 trackpad swipe monitor (NSEvent local monitor)
    func setupSwipeMonitor(
        onPrevious: @escaping @MainActor () -> Void,
        onNext: @escaping @MainActor () -> Void
    ) {
        // 1.5x deltaX 阈值。
        let swipeThreshold: CGFloat = 1.5
        let monitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel]) { [weak self] event in
            // deltaX 正负判断方向 (macOS: 右滑 = 正)
            let deltaX = event.scrollingDeltaX
            let deltaY = event.scrollingDeltaY
            guard abs(deltaX) > swipeThreshold,
                  abs(deltaX) > abs(deltaY) else { return event }
            Task { @MainActor in
                self?.consumeSwipe(
                    deltaX: deltaX,
                    onPrevious: onPrevious,
                    onNext: onNext
                )
            }
            return event
        }
        navSwipeMonitor = monitor
    }

    /// A single gesture must move exactly one photo. Every wheel event extends
    /// the quiet timer, so a continuous two-finger swipe (or one synthesized
    /// scroll split into begin/end phases) cannot skip several photos.
    @MainActor
    private func consumeSwipe(
        deltaX: CGFloat,
        onPrevious: @escaping @MainActor () -> Void,
        onNext: @escaping @MainActor () -> Void
    ) {
        swipeRearmTask?.cancel()
        swipeRearmTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 350_000_000)
            guard !Task.isCancelled else { return }
            self?.isSwipeCooling = false
            self?.swipeRearmTask = nil
        }
        guard !isSwipeCooling, zoomState.mode == .fit else { return }
        isSwipeCooling = true
        if deltaX > 0 {
            onPrevious()
        } else {
            onNext()
        }
    }

    /// 拆除 swipe monitor
    func teardownSwipeMonitor() {
        if let monitor = navSwipeMonitor {
            NSEvent.removeMonitor(monitor)
            navSwipeMonitor = nil
        }
        swipeRearmTask?.cancel()
        swipeRearmTask = nil
        isSwipeCooling = false
    }
}
