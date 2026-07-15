//
//  AppDelegate+WindowFrame.swift
//  ImageGallery
//
//  Persists and restores the main NSWindow frame across launches.

import AppKit

extension AppDelegate {
    private static let sizeWKey = UserDefaultsKeys.windowSizeWidth
    private static let sizeHKey = UserDefaultsKeys.windowSizeHeight
    private static let posXKey = UserDefaultsKeys.windowPosX
    private static let posYKey = UserDefaultsKeys.windowPosY

    func attachToAllWindows() {
        for window in NSApp.windows {
            attach(to: window)
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard let self else { return }
            for window in NSApp.windows {
                self.attach(to: window)
            }
        }
    }

    func attach(to window: NSWindow) {
        window.isRestorable = false
        window.restorationClass = nil
        window.toolbar?.autosavesConfiguration = false

        if window.delegate !== self {
            window.delegate = self
            applyStoredFrameIfAny(to: window)
        }
    }

    func applyStoredFrameIfAny(to window: NSWindow) {
        let defaults = AppRuntimeEnvironment.userDefaults()
        // Restore only when all four frame values are present.
        guard let w = defaults.object(forKey: Self.sizeWKey) as? Double,
              let h = defaults.object(forKey: Self.sizeHKey) as? Double,
              let x = defaults.object(forKey: Self.posXKey) as? Double,
              let y = defaults.object(forKey: Self.posYKey) as? Double else {
            return
        }
        let frame = NSRect(x: x, y: y, width: w, height: h)

        let visibleRatio: CGFloat = 0.3
        let isVisibleOnAnyScreen = NSScreen.screens.contains { screen in
            let intersection = frame.intersection(screen.visibleFrame)
            // At least 30% must be visible on a current display.
            guard intersection.width > 0, intersection.height > 0 else { return false }
            let visibleArea = intersection.width * intersection.height
            let frameArea = frame.width * frame.height
            return frameArea > 0 && visibleArea / frameArea >= visibleRatio
        }

        if isVisibleOnAnyScreen {
            window.setFrame(frame, display: true)
        } else {
            // Keep the user's size but recenter if the old display is gone.
            let primaryVisible = NSScreen.main?.visibleFrame ?? .zero
            let safeOrigin = NSPoint(
                x: primaryVisible.midX - frame.width / 2,
                y: primaryVisible.midY - frame.height / 2
            )
            let safeOriginClamped = NSPoint(
                x: max(primaryVisible.minX, min(safeOrigin.x, primaryVisible.maxX - frame.width)),
                y: max(primaryVisible.minY, min(safeOrigin.y, primaryVisible.maxY - frame.height))
            )
            let safeFrame = NSRect(origin: safeOriginClamped, size: frame.size)
            window.setFrame(safeFrame, display: true)
        }
    }

    func windowDidResize(_ notification: Notification) {
        saveFrame(from: notification.object as? NSWindow)
    }

    func windowDidMove(_ notification: Notification) {
        saveFrame(from: notification.object as? NSWindow)
    }

    private func saveFrame(from window: NSWindow?) {
        guard let window else { return }
        let frame = window.frame
        let defaults = AppRuntimeEnvironment.userDefaults()
        defaults.set(frame.size.width, forKey: Self.sizeWKey)
        defaults.set(frame.size.height, forKey: Self.sizeHKey)
        defaults.set(frame.origin.x, forKey: Self.posXKey)
        defaults.set(frame.origin.y, forKey: Self.posYKey)
    }
}
