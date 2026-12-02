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
        applyIdentifier()
    }

    func applyIdentifier() {
        guard let window else { return }
        window.identifier = windowIdentifier
        guard windowIdentifier == SettingsWindowScenePolicy.windowIdentifier else { return }
        // Settings is a two-column surface without a navigation bar. The
        // scene-level .windowStyle(.hiddenTitleBar) keeps the window's
        // full-size content mask but macOS still draws the scene title and a
        // titlebar separator. Hide both so the columns run to the top edge;
        // the traffic lights remain as the only window chrome.
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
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
