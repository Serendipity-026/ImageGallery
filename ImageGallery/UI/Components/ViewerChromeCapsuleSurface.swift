import SwiftUI

/// Shared material treatment for compact, non-interactive viewer feedback.
/// It keeps position and zoom feedback readable over photos while respecting
/// macOS transparency and contrast preferences.
struct ViewerChromeCapsuleSurface: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        content
            .background {
                Capsule().fill(surfaceStyle)
            }
            .overlay {
                Capsule().strokeBorder(
                    Color(nsColor: .separatorColor).opacity(borderOpacity),
                    lineWidth: borderWidth
                )
            }
    }

    private var surfaceStyle: AnyShapeStyle {
        reduceTransparency
            ? AnyShapeStyle(Color(nsColor: .windowBackgroundColor))
            : AnyShapeStyle(.thinMaterial)
    }

    private var borderOpacity: Double {
        increaseContrastOverride ? 0.9 : 0.5
    }

    private var borderWidth: CGFloat {
        increaseContrastOverride ? BorderWidth.standard : BorderWidth.hairline
    }
}

extension View {
    func viewerChromeCapsuleSurface() -> some View {
        modifier(ViewerChromeCapsuleSurface())
    }
}
