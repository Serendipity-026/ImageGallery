//
//  PhotoDetailKeyboardHandler.swift
//  ImageGallery
//
//  Centralized keyboard handling for the large-photo viewer.
//
//  快捷键清单:
//   - ← / → : 上一张 / 下一张
//   - Space: 文档翻屏，图片时下一张，音视频时播放 / 暂停
//   - Z: fit ↔ actualSize 切换
//   - ⌘+: 放大（走 View menu Commands）
//   - ⌘-: 缩小
//   - I: 显示 / 隐藏 Inspector
//   - T: 显示 / 隐藏胶片带
//   - 按住 Shift: 临时放大胶片带
//   - Delete: 删除或移到回收站
//   - Esc: 先关闭详情面板，再退出大图查看
//
//  键盘快捷键分工：菜单命令经 focused actions 路由，此 handler
//  仅接管需要查看器局部焦点的无修饰键。
//
//  实现机制 (SwiftUI macOS 14+):
//   - .focusable() 让 view 接收键盘焦点
//   - .onKeyPress(key, phases: .down) { ... return .handled }
//   - Color.clear.frame(0,0) 作为焦点宿主 (不可见, 不影响布局)
//

import AppKit
import SwiftUI

extension EnvironmentValues {
    // The long-lived viewer monitor needs the live presentation state of its own window.
    @Entry var messageCenterPresentation: Binding<Bool> = .constant(false)
}

/// 集中所有大图查看页快捷键
/// Color.clear + .focusable + .onKeyPress 模式
@MainActor final class PlaybackButtonFocusState {
    var activate: (() -> Void)?
    weak var mediaSession: MediaPlaybackSession?
}

struct PhotoDetailKeyboardHandler: View {
    @Environment(\.messageCenterPresentation) private var messages
    @FocusState private var isFocused: Bool
    @State private var eventMonitor = ViewerKeyboardEventMonitor()
    @State private var focusRestoreRequest = 0
    let isTextInputActive: Bool
    let playbackFocusState: PlaybackButtonFocusState
    let onPrev: () -> Void
    let onNext: () -> Void
    let onRead: (DocumentReadingSession.Scroll) -> Bool
    let onSpace: () -> Void
    let onToggleZoom: () -> Void
    let onDismiss: () -> Void
    let onDelete: () -> Void
    let onToggleInspector: () -> Void
    let onToggleSlideshow: () -> Void
    let onToggleFilmstrip: () -> Void
    let onFilmstripExpansionChanged: (Bool) -> Void

    var body: some View {
        Color.clear
            // A zero-sized focus host is not eligible to become AppKit's first
            // responder reliably. One point remains visually inert but focusable.
            .frame(width: 1, height: 1)
            .focusable()
            .focused($isFocused)
            .focusEffectDisabled()
            .background {
                ViewerKeyboardWindowAnchor { eventMonitor.attach(to: $0) }
            }
            .onAppear {
                eventMonitor.start(
                    keyHandler: handleWindowKeyEvent,
                    modifierFlagsChanged: { flags in
                        onFilmstripExpansionChanged(PhotoViewerFilmstripAvailability.isEnabled && canHandleViewerShortcut && flags.contains(.shift))
                    }
                )
            }
            .task(id: focusRestoreRequest) {
                // Let removed editors and modal panels finish releasing their
                // responder. Restore only vacant focus in this Viewer window,
                // never input owned by another window or interactive control.
                await Task.yield()
                await Task.yield()
                guard !Task.isCancelled, !isTextInputActive,
                      let window = NSApp.keyWindow,
                      eventMonitor.owns(window), eventMonitor.accepts(window),
                      window.firstResponder === window else { return }
                isFocused = true
            }
            .onDisappear {
                eventMonitor.stop()
                // A local monitor may not receive the final flagsChanged event
                // when the viewer resigns key status. Never carry a temporary
                // Shift-expanded filmstrip into the next presentation.
                onFilmstripExpansionChanged(false)
            }
            .onChange(of: isTextInputActive) { _, isActive in
                // Text entry owns the keyboard while the inspector is edited.
                // Clear any prior modifier-driven expansion immediately rather
                // than relying on a later key-up event that may be routed to
                // the native text control.
                // Starting an edit must cancel an older deferred restoration
                // too; its captured text-input value may already be stale.
                focusRestoreRequest += 1
                if isActive {
                    isFocused = false
                    onFilmstripExpansionChanged(false)
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
                if !eventMonitor.accepts(NSApp.keyWindow) {
                    onFilmstripExpansionChanged(false)
                } else if eventMonitor.owns(NSApp.keyWindow) {
                    focusRestoreRequest += 1
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didUpdateNotification)) { notification in
                // An animated inspector can release its field editor after
                // the state-change task has already run. Observe the actual
                // vacant responder rather than guessing an animation delay.
                guard !isFocused, !isTextInputActive,
                      let window = notification.object as? NSWindow,
                      window === NSApp.keyWindow,
                      eventMonitor.owns(window), eventMonitor.accepts(window),
                      window.firstResponder === window else { return }
                isFocused = true
            }
            .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { notification in
                if eventMonitor.owns(notification.object as? NSWindow) {
                    isFocused = false
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
                onFilmstripExpansionChanged(false)
            }
            .onKeyPress(.leftArrow) {
                guard canHandleViewerShortcut else { return .ignored }
                onPrev()
                return .handled
            }
            .onKeyPress(.rightArrow) {
                guard canHandleViewerShortcut else { return .ignored }
                onNext()
                return .handled
            }
            .onKeyPress(.space) {
                guard canHandleViewerShortcut else { return .ignored }
                if let activate = playbackFocusState.activate { activate(); return .handled }
                if !onRead(.pageDown) { onSpace() }
                return .handled
            }
            .onKeyPress("z", phases: .down) { _ in
                guard canHandleViewerShortcut else { return .ignored }
                onToggleZoom()
                return .handled
            }
            .onKeyPress("i", phases: .down) { _ in
                guard canHandleViewerShortcut else { return .ignored }
                onToggleInspector()
                return .handled
            }
            .onKeyPress("t", phases: .down) { _ in
                guard canHandleViewerShortcut, PhotoViewerFilmstripAvailability.isEnabled else { return .ignored }
                onToggleFilmstrip()
                return .handled
            }
            .onKeyPress("p", phases: .down) { _ in
                guard canHandleViewerShortcut else { return .ignored }
                onToggleSlideshow()
                return .handled
            }
            .onKeyPress(.delete) {
                guard canHandleViewerShortcut else { return .ignored }
                onDelete()
                return .handled
            }
            .onKeyPress(.escape) {
                guard canHandleViewerShortcut else { return .ignored }
                onDismiss()
                return .handled
            }
    }

    private func handleWindowKeyEvent(_ event: NSEvent) -> NSEvent? {
        // A transient popover can leave the viewer window key. Escape must
        // dismiss only that popover, never the underlying document.
        if messages.wrappedValue {
            return dismissMessageCenter(on: event)
        }
        if handleSliderKey(event) {
            return nil
        }
        if handleDocumentScrollKey(event) {
            return nil
        }
        if handleMediaShortcut(event) {
            return nil
        }
        guard shouldHandleViewerKey(event) else { return event }
        return handleViewerShortcut(event)
    }

    /// While the message center popover is up, only Escape is consumed.
    private func dismissMessageCenter(on event: NSEvent) -> NSEvent? {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if event.keyCode == 53 && flags.isEmpty {
            messages.wrappedValue = false
            return nil
        }
        return event
    }

    private func handleSliderKey(_ event: NSEvent) -> Bool {
        guard eventMonitor.accepts(event.window),
              let slider = event.window?.firstResponder as? ContinuousSliderControl else { return false }
        return slider.handleSliderKey(event)
    }

    private func handleDocumentScrollKey(_ event: NSEvent) -> Bool {
        guard eventMonitor.owns(event.window), canHandleViewerShortcut,
              let scroll = DocumentReadingSession.Scroll.key(event.keyCode, modifiers: event.modifierFlags)
        else { return false }
        return onRead(scroll)
    }

    /// The timeline owns arrow keys, but it must not swallow media commands
    /// after a pointer seek. Text fields, panels and modified keys keep priority.
    private func handleMediaShortcut(_ event: NSEvent) -> Bool {
        let slider = event.window?.firstResponder as? ContinuousSliderControl
        let mediaSlider = slider?.acceptsMediaShortcuts == true
        guard let session = playbackFocusState.mediaSession,
              eventMonitor.accepts(event.window), !isTextInputActive,
              !MainWindowKeyboardFocusPolicy.isTextInputActive,
              event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty,
              canHandleViewerShortcut || mediaSlider,
              event.keyCode != 49 || mediaSlider,
              let key = event.charactersIgnoringModifiers?.lowercased()
        else { return false }
        return session.handleMediaShortcut(key, repeated: event.isARepeat)
    }

    private func shouldHandleViewerKey(_ event: NSEvent) -> Bool {
        canHandleViewerShortcut
            && eventMonitor.accepts(event.window)
            && event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty
            && !MainWindowKeyboardFocusPolicy.isTextInputResponder(event.window?.firstResponder)
    }

    private func handleViewerShortcut(_ event: NSEvent) -> NSEvent? {
        switch event.keyCode {
        case 123:
            onPrev()
        case 124:
            onNext()
        case 49:
            return handleSpaceKey(event)
        case 51:
            onDelete()
        case 53:
            onDismiss()
        default:
            return handleCharacterShortcut(event)
        }
        return nil
    }

    private func handleSpaceKey(_ event: NSEvent) -> NSEvent? {
        if event.isARepeat && playbackFocusState.mediaSession != nil { return nil }
        if let activate = playbackFocusState.activate { activate(); return nil }
        if !onRead(.pageDown) { onSpace() }
        return nil
    }

    private func handleCharacterShortcut(_ event: NSEvent) -> NSEvent? {
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "z": onToggleZoom()
        case "i": onToggleInspector()
        case "t":
            guard PhotoViewerFilmstripAvailability.isEnabled else { return event }
            onToggleFilmstrip()
        case "p": onToggleSlideshow()
        default: return event
        }
        return nil
    }

    private var canHandleViewerShortcut: Bool {
        !messages.wrappedValue && eventMonitor.accepts(NSApp.keyWindow)
            && !isTextInputActive && !MainWindowKeyboardFocusPolicy.isTextInputActive
            && !(NSApp.keyWindow?.firstResponder is NSControl)
    }
}

/// Delivers Viewer shortcuts even while a non-modal AppKit panel is key.
/// The monitor is installed only for the lifetime of the Viewer and passes
/// through all text-entry events untouched.
@MainActor
private final class ViewerKeyboardEventMonitor {
    private var monitor: Any?
    private weak var ownerWindow: NSWindow?

    func attach(to window: NSWindow?) {
        ownerWindow = window
    }

    func owns(_ window: NSWindow?) -> Bool {
        guard let ownerWindow, let window else { return false }
        return window === ownerWindow
    }

    func accepts(_ window: NSWindow?) -> Bool {
        guard let ownerWindow, let window else { return false }
        let isAssociatedInspector = window.parent === ownerWindow
            && window.identifier?.rawValue == PhotoInfoInspectorPanelIdentity.windowIdentifier
        return ViewerKeyboardRoutingPolicy.accepts(
            isOwnerWindow: window === ownerWindow,
            isAssociatedInspector: isAssociatedInspector,
            hasModalWindow: NSApp.modalWindow != nil,
            hasAttachedSheet: ownerWindow.attachedSheet != nil || window.attachedSheet != nil
        )
    }

    func start(
        keyHandler: @escaping (NSEvent) -> NSEvent?,
        modifierFlagsChanged: @escaping (NSEvent.ModifierFlags) -> Void
    ) {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            // Modifier events may have no window. Resolve only those against
            // the current key window; never use that fallback for key actions.
            let window = event.type == .flagsChanged ? (event.window ?? NSApp.keyWindow) : event.window
            guard self?.accepts(window) == true else {
                if event.type == .flagsChanged { modifierFlagsChanged([]) }
                return event
            }
            if event.type == .flagsChanged {
                modifierFlagsChanged(event.modifierFlags)
                return event
            }
            return keyHandler(event)
        }
    }

    func stop() {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
    }

}

/// Captures only this view's host window; does not search the application's
/// window list or change first responder in unrelated scenes.
private struct ViewerKeyboardWindowAnchor: NSViewRepresentable {
    let onWindowChange: (NSWindow?) -> Void

    func makeNSView(context: Context) -> PanelAnchorView {
        PanelAnchorView(onWindowChange: onWindowChange)
    }

    func updateNSView(_ nsView: PanelAnchorView, context: Context) {
        nsView.onWindowChange = onWindowChange
        onWindowChange(nsView.window)
    }

    static func dismantleNSView(_ nsView: PanelAnchorView, coordinator: ()) {
        nsView.onWindowChange(nil)
        nsView.onWindowChange = { _ in }
    }
}
