import SwiftUI

enum FeedbackSurfaceTone {
    case neutral
    case critical

    static let neutralBackingOpacity = 0.96
    static let criticalTintOpacity = 0.06

    var tint: Color? { self == .critical ? InkPalette.errorInk : nil }
}

enum FeedbackPresentationMetrics {
    static let detailInset = Spacing.lg + Spacing.sm
    static let maximumWidth: CGFloat = 520
}

struct FeedbackSurface: ViewModifier {
    let tone: FeedbackSurfaceTone
    var isPanel = false
    @Environment(\.colorScheme) private var colorScheme
    private var preferences = OverlayPreferences()

    init(tone: FeedbackSurfaceTone, isPanel: Bool = false) {
        self.tone = tone
        self.isPanel = isPanel
    }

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
                    .shadow(
                        color: style == .material ? shadow.color : .clear,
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
    var label = Copy.Navigation.toastCloseHelp
    let action: () -> Void

    var body: some View {
        InspectorCloseButton(label: label, identifier: identifier, action: action)
    }
}

extension EnvironmentValues {
    @Entry var inMessageCenter = false
}

/// Current operations and history share a leading status column and trailing controls.
struct MessageHeading<Title: View, Controls: View>: View {
    @Environment(\.colorSchemeContrast) private var contrast
    #if DEBUG
        @Environment(\.simulateIncreasedContrast) private var simulatedContrast
    #else
        private var simulatedContrast: Bool { false }
    #endif
    let type: ToastType
    var isHistory = false
    @ViewBuilder var title: () -> Title
    @ViewBuilder var controls: () -> Controls

    private var statusTint: Color {
        guard contrast != .increased, !simulatedContrast, !increaseContrastOverride else { return type.tint }
        switch type {
        case .info, .success: return type.tint.mix(with: Surface.textSecondary, by: 0.32)
        case .warning: return type.tint.mix(with: Surface.textSecondary, by: 0.12)
        case .error: return type.tint
        }
    }

    var body: some View {
        let rowHeight = isHistory ? LayoutMetrics.compactControlHeight : LayoutMetrics.controlHeight
        HStack(alignment: .top, spacing: Spacing.sm) {
            Image(systemName: type.icon)
                .font(Typography.body)
                .foregroundStyle(statusTint)
                .frame(width: Spacing.lg, height: rowHeight)
                .accessibilityHidden(true)
            title()
                .font(isHistory ? Typography.body.weight(.regular) : Typography.body)
                .foregroundStyle(Surface.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: rowHeight, alignment: .leading)
            HStack(spacing: Spacing.xs) { controls() }
                .fixedSize()
                .frame(minHeight: rowHeight)
        }
    }
}
