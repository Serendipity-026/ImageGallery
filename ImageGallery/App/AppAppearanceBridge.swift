import AppKit
import SwiftUI

/// Applies the persisted appearance mode at the AppKit layer.
///
/// SwiftUI's `preferredColorScheme` updates the hosting view, but a window that
/// was previously forced to light or dark keeps its explicit `NSAppearance`
/// after the preference returns to "follow system". Clearing that override is
/// what makes "跟随系统" actually follow macOS again.
@MainActor
enum AppAppearanceCoordinator {
    static func apply(_ mode: AppearanceMode) {
        let appearance = mode.appKitAppearance
        if NSApp.appearance !== appearance {
            NSApp.appearance = appearance
        }
        for window in NSApp.windows where window.isVisible {
            if window.appearance !== appearance {
                window.appearance = appearance
            }
        }
    }
}

private struct AppAppearanceBridge: NSViewRepresentable {
    let mode: AppearanceMode

    func makeNSView(context: Context) -> NSView {
        let view = NSView(frame: .zero)
        view.isHidden = true
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        let mode = mode
        // Let SwiftUI finish applying `preferredColorScheme` first, then clear
        // or replace the window override. Doing this synchronously can be
        // overwritten by the same update pass.
        DispatchQueue.main.async {
            AppAppearanceCoordinator.apply(mode)
        }
    }
}

private extension AppearanceMode {
    var appKitAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        @unknown default: return nil
        }
    }
}

extension View {
    func appliesAppAppearance(_ mode: AppearanceMode) -> some View {
        background(
            AppAppearanceBridge(mode: mode)
                .frame(width: 0, height: 0)
        )
    }
}
