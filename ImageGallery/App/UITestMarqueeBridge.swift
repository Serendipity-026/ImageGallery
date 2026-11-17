//
//  UITestMarqueeBridge.swift
//  ImageGallery
//
//  Debug-only UI-test bridge for pointer gestures.
//
//  XCUITest's synthesized press-and-drag re-resolves accessibility frames
//  between interpolated events; a SwiftUI refresh mid-gesture makes a frame
//  read `inf` and the whole event stream is silently dropped (the app never
//  sees even the initial mouseDown). Direct CGEventPost from the runner is
//  dropped as well because only testmanagerd holds the injection entitlement.
//
//  The UI-test runner therefore posts one distributed notification and this
//  bridge replays the gesture as native NSEvents through NSApp.sendEvent, so
//  the real responder chain — hit testing, mouseDown/dragged/up overrides,
//  the drag-start policy, marquee selection and its AX publication — all run
//  in-process exactly as they would for a physical pointer. Shipping builds
//  never install the observer.
//

#if DEBUG

import AppKit
import os

extension Notification.Name {
    /// Payload (notification object): "<startFx>,<startFy> <endFx>,<endFy>"
    /// — fractions of the photo grid collection view's bounds.
    static let uitestMarqueeRequest = Notification.Name(
        "com.iridescent.ImageGallery.uitestMarqueeRequest"
    )
}

@MainActor
enum UITestMarqueeBridge {
    private static var observerToken: NSObjectProtocol?

    static func installIfNeeded() {
        guard observerToken == nil,
              AppRuntimeEnvironment.isUITestLaunchRequested() else { return }
        observerToken = DistributedNotificationCenter.default().addObserver(
            forName: .uitestMarqueeRequest,
            object: nil,
            queue: .main
        ) { note in
            let payload = note.object as? String
            MainActor.assumeIsolated {
                handle(payload: payload)
            }
        }
    }

    static func teardown() {
        if let token = observerToken {
            DistributedNotificationCenter.default().removeObserver(token)
            observerToken = nil
        }
    }

    static func handle(payload: String?) {
        guard let payload else { return }
        let parts = payload.split(separator: " ")
        guard parts.count == 2,
              let start = fractionPoint(parts[0]),
              let end = fractionPoint(parts[1]),
              let collectionView = findPhotoCollectionView(),
              collectionView.window != nil else {
            Logger.app.notice("uitestMarquee ignored payload=\(payload, privacy: .public)")
            return
        }

        let bounds = collectionView.bounds
        let startView = NSPoint(
            x: bounds.minX + bounds.width * start.x,
            y: bounds.minY + bounds.height * start.y
        )
        let endView = NSPoint(
            x: bounds.minX + bounds.width * end.x,
            y: bounds.minY + bounds.height * end.y
        )
        dispatch(
            on: collectionView,
            from: collectionView.convert(startView, to: nil),
            to: collectionView.convert(endView, to: nil)
        )
    }

    private static func fractionPoint(_ text: Substring) -> NSPoint? {
        let values = text.split(separator: ",").compactMap { Double($0) }
        guard values.count == 2,
              (0.0...1.0).contains(values[0]),
              (0.0...1.0).contains(values[1]) else { return nil }
        return NSPoint(x: values[0], y: values[1])
    }

    private static func findPhotoCollectionView() -> NativePhotoCollectionView? {
        guard let window = NSApp.keyWindow ?? NSApp.windows.first(where: \.isVisible) else {
            return nil
        }
        return find(in: window.contentView)
    }

    private static func find(in view: NSView?) -> NativePhotoCollectionView? {
        guard let view else { return nil }
        if let grid = view as? NativePhotoCollectionView { return grid }
        for child in view.subviews {
            if let found = find(in: child) { return found }
        }
        return nil
    }

    private static func dispatch(on collectionView: NSCollectionView, from start: NSPoint, to end: NSPoint) {
        guard let window = collectionView.window else { return }
        func event(_ type: NSEvent.EventType, at point: NSPoint) -> NSEvent {
            NSEvent.mouseEvent(
                with: type,
                location: point,
                modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: type == .leftMouseDragged ? 0 : 1,
                pressure: type == .leftMouseUp ? 0 : 1
            )!
        }

        Logger.app.notice(
            "uitestMarquee dispatch start=\(start.x, privacy: .public),\(start.y, privacy: .public) end=\(end.x, privacy: .public),\(end.y, privacy: .public)"
        )
        // Deliver down → interpolated drags → up with the runloop turning
        // between phases, mirroring a real gesture's timing.
        let steps = 8
        var phase = 0
        func advance() {
            if phase == 0 {
                NSApp.sendEvent(event(.leftMouseDown, at: start))
            } else if phase <= steps {
                let progress = CGFloat(phase) / CGFloat(steps)
                NSApp.sendEvent(event(.leftMouseDragged, at: NSPoint(
                    x: start.x + (end.x - start.x) * progress,
                    y: start.y + (end.y - start.y) * progress
                )))
            } else {
                NSApp.sendEvent(event(.leftMouseUp, at: end))
                return
            }
            phase += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.03, execute: advance)
        }
        advance()
    }
}

#endif
