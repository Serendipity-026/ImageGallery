//
//  MainWindowReopenBridge.swift
//  ImageGallery
//
//  Narrow bridge from AppKit's Dock reopen callback to the SwiftUI main Window.
//

import AppKit
import SwiftUI

enum MainWindowScenePolicy {
    static let sceneID = "main"
    static let windowIdentifier = NSUserInterfaceItemIdentifier("ImageGallery.MainWindow")
    static let supportsMultipleWindows = false
}

enum SettingsWindowScenePolicy {
    static let windowIdentifier = NSUserInterfaceItemIdentifier("ImageGallery.SettingsWindow")
}

private struct WindowIdentityView: NSViewRepresentable {
    let identifier: NSUserInterfaceItemIdentifier

    func makeNSView(context: Context) -> NSView {
        WindowIdentityNSView(identifier: identifier)
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        guard let identityView = nsView as? WindowIdentityNSView else { return }
        identityView.windowIdentifier = identifier
        identityView.applyIdentifier()
    }
}

private final class WindowIdentityNSView: NSView {
    var windowIdentifier: NSUserInterfaceItemIdentifier
    private var titlebarTimer: Timer?
    #if DEBUG
    private var appliedUITestWindowSize = false
    #endif

    init(identifier: NSUserInterfaceItemIdentifier) {
        self.windowIdentifier = identifier
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil {
            titlebarTimer?.invalidate()
            titlebarTimer = nil
        }
        applyIdentifier()
    }

    func applyIdentifier() {
        guard let window else { return }
        window.identifier = windowIdentifier
        #if DEBUG
        if windowIdentifier == MainWindowScenePolicy.windowIdentifier,
           !appliedUITestWindowSize,
           AppRuntimeEnvironment.isUITesting(),
           AppRuntimeEnvironment.isUITestLaunchRequested() {
            appliedUITestWindowSize = true
            DispatchQueue.main.async { [weak window] in
                guard let window, let screen = NSScreen.screens.first else { return }
                // AppKit remembers the last frame outside the isolated defaults
                // suite. Reset it per launch, including after a short-window test.
                // XCTest also crops screenshots against the primary display.
                let bounds = screen.visibleFrame
                let short = ProcessInfo.processInfo.arguments.contains("-uitest-short-window")
                let narrow = ProcessInfo.processInfo.arguments.contains("-uitest-narrow-window")
                let libraryMinimum = LayoutMetrics.mainContentMinWidth + PhotosSidebarWidthPolicy.minimum
                let width = min(bounds.width, narrow ? libraryMinimum : 1470)
                let height = min(bounds.height, short || narrow ? 500 : 923)
                window.setFrame(NSRect(x: bounds.midX - width / 2, y: bounds.midY - height / 2,
                                       width: width, height: height), display: true)
            }
        }
        #endif
        guard windowIdentifier == SettingsWindowScenePolicy.windowIdentifier else { return }
        // Settings is a two-column surface without a navigation bar. The
        // scene-level .windowStyle(.hiddenTitleBar) keeps the window's
        // full-size content mask but macOS still draws the scene title and a
        // titlebar separator. Hide both so the columns run to the top edge;
        // the traffic lights remain as the only window chrome.
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        // macOS 26 recreates the titlebar backing after the window is
        // ordered in, which resets titlebarAppearsTransparent to false and
        // reintroduces the hover-tinted strip. Re-apply after layout settles,
        // and hide the backing views themselves if AppKit still draws them.
        window.backgroundColor = ContentCanvasPalette.dynamicColor
        for delay in [0.1, 0.3, 0.6, 1.0, 1.5] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self, let window = self.window else { return }
                window.titleVisibility = .hidden
                window.titlebarAppearsTransparent = true
                window.titlebarSeparatorStyle = .none
                self.hideTitlebarBacking(in: window)
            }
        }
        // AppKit re-applies its hover tint whenever the pointer enters the
        // titlebar, so keep the settings chrome clear for as long as the
        // window is alive. Only one settings window exists, and the tick is
        // a handful of property writes.
        titlebarTimer?.invalidate()
        let timer = Timer(timeInterval: 0.2, repeats: true) { [weak self] timer in
            guard let self else {
                timer.invalidate()
                return
            }
            // This timer is installed exclusively on RunLoop.main below.
            MainActor.assumeIsolated {
                guard let window = self.window else {
                    self.titlebarTimer?.invalidate()
                    self.titlebarTimer = nil
                    return
                }
                window.titleVisibility = .hidden
                window.titlebarAppearsTransparent = true
                window.titlebarSeparatorStyle = .none
                self.hideTitlebarBacking(in: window)
            }
        }
        titlebarTimer = timer
        RunLoop.main.add(timer, forMode: .common)
    }

    /// AppKit can keep drawing `NSTitlebarBackgroundView` even after
    /// `titlebarAppearsTransparent` is set. Hide only the backing layers;
    /// the traffic-light widgets live in `NSTitlebarView` and stay visible.
    private func hideTitlebarBacking(in window: NSWindow) {
        guard let frame = window.contentView?.superview else { return }
        for view in frame.subviews {
            let name = String(describing: type(of: view))
            if name == "NSTitlebarBackgroundView" || name == "_NSTitlebarDecorationView" {
                view.isHidden = true
            }
            for sub in view.subviews {
                let subName = String(describing: type(of: sub))
                if subName == "NSTitlebarBackgroundView" || subName == "_NSTitlebarDecorationView" {
                    sub.isHidden = true
                }
            }
        }
    }
}

struct MainWindowReopenRegistration: ViewModifier {
    @Environment(\.openWindow) private var openWindow

    func body(content: Content) -> some View {
        content
            .background(
                WindowIdentityView(identifier: MainWindowScenePolicy.windowIdentifier)
                    .frame(width: 0, height: 0)
            )
            .onAppear {
                let action = openWindow
                (NSApp.delegate as? AppDelegate)?.registerMainWindowReopenAction {
                    action(id: MainWindowScenePolicy.sceneID)
                }
            }
    }
}

extension View {
    func registersMainWindowReopenAction() -> some View {
        modifier(MainWindowReopenRegistration())
    }

    func registersSettingsWindowIdentity() -> some View {
        background(
            WindowIdentityView(identifier: SettingsWindowScenePolicy.windowIdentifier)
                .frame(width: 0, height: 0)
        )
    }
}

struct MainWindowReopenCommands: Commands {
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(after: .windowList) {
            Button(MainWindowReopenCommandBridge.title) {
                openWindow(id: MainWindowScenePolicy.sceneID)
            }
        }
    }
}

enum MainWindowReopenCommandBridge {
    static let title = String(localized: "showLibraryWindow", defaultValue: "显示图库")

    /// Invokes the app-level SwiftUI reopen command when restoration launches
    /// with no rendered scene from which to capture OpenWindowAction.
    @discardableResult
    static func performReopenCommand(in menu: NSMenu? = NSApp.mainMenu) -> Bool {
        guard let item = findReopenItem(in: menu) else { return false }
        guard let action = item.action else { return false }
        return NSApp.sendAction(action, to: item.target, from: item)
    }

    private static func findReopenItem(in menu: NSMenu?) -> NSMenuItem? {
        guard let menu else { return nil }
        // Identify the Window menu by its native Minimize command instead of
        // relying on a localized top-level title, then select our direct item.
        guard let windowMenu = menu.items.compactMap(\.submenu).first(where: { submenu in
            submenu.items.contains { $0.action == #selector(NSWindow.performMiniaturize(_:)) }
        }) else {
            return nil
        }
        return windowMenu.items.first { $0.title == title && $0.submenu == nil }
    }
}
