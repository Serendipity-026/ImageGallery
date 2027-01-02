import SwiftUI

/// Shared material treatment for compact, non-interactive viewer feedback.
/// It keeps position and zoom feedback readable over photos while respecting
/// macOS transparency and contrast preferences.
struct ViewerChromeCapsuleSurface: ViewModifier {
    private var preferences = OverlayPreferences()

    init() {}

    func body(content: Content) -> some View {
        let style = preferences.rendering
        content
            .background { Capsule().fill(style.fill(.thinMaterial)) }
            .overlay {
                Capsule().strokeBorder(style.border, lineWidth: style.lineWidth)
                    .allowsHitTesting(false)
            }
    }
}

extension View {
    func viewerChromeCapsuleSurface() -> some View {
        modifier(ViewerChromeCapsuleSurface())
    }
}
