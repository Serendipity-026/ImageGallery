import SwiftUI

enum FeedbackSurfaceTone {
    case neutral
    case critical

    var tint: Color? { self == .critical ? InkPalette.errorInk : nil }
}

enum FeedbackPresentationMetrics {
    static let maximumWidth: CGFloat = 520
}

struct FeedbackSurface: ViewModifier {
    let tone: FeedbackSurfaceTone
    var isPanel = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let strong = contrast == .increased || increaseContrastOverride
        let shape = RoundedRectangle(cornerRadius: isPanel ? Radius.floating : Radius.popover, style: .continuous)
        let shadow = isPanel ? Elevation.elevated : Elevation.toast(for: colorScheme)
        let border = strong ? Surface.textSecondary : Surface.separator
        return content
            .background {
                shape.fill(Surface.overlayFill(.regularMaterial, reduceTransparency: reduceTransparency || strong))
                    .overlay { shape.fill((tone.tint ?? .clear).opacity(0.06)) }
            }
            .overlay {
                shape.strokeBorder(tone.tint ?? border, lineWidth: strong ? BorderWidth.standard : BorderWidth.hairline)
                    .allowsHitTesting(false)
            }
            .shadow(color: shadow.color, radius: shadow.radius, x: shadow.x, y: shadow.y)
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
