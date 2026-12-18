import SwiftUI

enum FeedbackSurfaceTone {
    case neutral
    case critical

    static let neutralBackingOpacity = 0.96
    static let criticalTintOpacity = 0.06

    var tint: Color? { self == .critical ? InkPalette.errorInk : nil }
}

enum FeedbackPresentationMetrics {
    static let maximumWidth: CGFloat = 520
}

struct FeedbackSurface: ViewModifier {
    let tone: FeedbackSurfaceTone
    var isPanel = false
    @Environment(\.colorScheme) private var colorScheme
    private var preferences = OverlayPreferences()

    func body(content: Content) -> some View {
        let style = preferences.rendering
        let backing: OverlayRendering = tone == .critical && style == .material ? .opaque : style
        let shape = RoundedRectangle(cornerRadius: isPanel ? Radius.floating : Radius.popover, style: .continuous)
        let shadow = isPanel ? Elevation.elevated : Elevation.toast(for: colorScheme)
        content
            .background {
                shape.fill(backing.fill(.regularMaterial))
                    .overlay {
                        // Keep text over photographs close to its calibrated background.
                        if backing == .material {
                            shape.fill(Surface.chrome.opacity(FeedbackSurfaceTone.neutralBackingOpacity))
                        }
                        if let tint = tone.tint { shape.fill(tint.opacity(FeedbackSurfaceTone.criticalTintOpacity)) }
                    }
                    .shadow(color: style == .material ? shadow.color : .clear,
                            radius: shadow.radius, x: shadow.x, y: shadow.y)
            }
            .overlay {
                shape.strokeBorder(tone.tint ?? style.border, lineWidth: style.lineWidth)
                    .allowsHitTesting(false)
            }
    }
}

extension View {
    func feedbackSurface(tone: FeedbackSurfaceTone = .neutral) -> some View {
        modifier(FeedbackSurface(tone: tone))
    }
}

struct FeedbackPlaceholder: View {
    let title: String
    let symbol: String

    var body: some View {
        Label(title, systemImage: symbol)
            .font(Typography.supportingText)
            .foregroundStyle(Surface.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .combine)
    }
}

struct FeedbackCloseButton: View {
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: IconNames.xmark)
                .font(Typography.caption.weight(.semibold))
                .frame(width: LayoutMetrics.compactControlHeight, height: LayoutMetrics.compactControlHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Surface.textSecondary)
        .help(Copy.toastCloseHelp)
        .accessibilityIdentifier(identifier)
        .accessibilityLabel(Copy.toastCloseHelp)
    }
}
