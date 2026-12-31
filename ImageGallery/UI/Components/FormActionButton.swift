import SwiftUI

/// The visual emphasis of an action in a settings form. Call sites choose the
/// role explicitly so an operation row cannot accidentally promote every
/// button it contains to the same importance.
enum FormActionEmphasis {
    case commit
    case primary
    case secondary
    case replacement
}

struct FormActionButton: View {
    let title: String
    let emphasis: FormActionEmphasis
    let loadingDescription: String?
    let action: () -> Void

    init(
        _ title: String,
        emphasis: FormActionEmphasis,
        loadingDescription: String? = nil,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.emphasis = emphasis
        self.loadingDescription = loadingDescription
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                // The label owns the intrinsic size even while busy.
                .opacity(loadingDescription == nil ? 1 : 0)
                .overlay {
                    if loadingDescription != nil {
                        ProgressView()
                            .controlSize(.small)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
        }
        .buttonStyle(FormActionButtonStyle(emphasis: emphasis))
        .disabled(loadingDescription != nil)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(loadingDescription ?? ""))
    }
}

struct FormActionButtonStyle: ButtonStyle {
    let emphasis: FormActionEmphasis
    @Environment(\.inMessageCenter) private var inMessageCenter
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.controlActiveState) private var windowState
    @State private var hovered = false

    private var increasedContrast: Bool { contrast == .increased || increaseContrastOverride }

    private var foreground: Color {
        switch emphasis {
        case .commit: scheme == .dark ? .black : .white
        case .primary: Surface.textPrimary
        case .secondary: increasedContrast ? Surface.textPrimary : InkPalette.link
        case .replacement: InkPalette.replacement
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        let compact = inMessageCenter && emphasis == .primary
        let shape = RoundedRectangle(cornerRadius: compact ? Radius.sm : Radius.md, style: .continuous)
        let commit = emphasis == .commit
        let interactive = enabled && windowState != .inactive
        let pressed = interactive && configuration.isPressed
        let highlighted = interactive && hovered
        let background: Color = if commit {
            InkPalette.link
        } else if pressed {
            Surface.pressed
        } else if compact {
            highlighted ? Surface.hover : Surface.textPrimary.opacity(0.035)
        } else {
            Surface.chrome
        }
        let pressTint: Color = scheme == .dark ? .white : .black
        let edge: Color = if pressed && increasedContrast {
            foreground
        } else if pressed || increasedContrast {
            commit ? Surface.textPrimary : Surface.textSecondary
        } else if highlighted {
            (commit ? Surface.textPrimary : Surface.textSecondary).opacity(0.65)
        } else {
            commit ? .clear : Surface.separator
        }

        configuration.label
            .font(compact ? Typography.panelAction : Typography.body)
            .foregroundStyle(foreground)
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: compact ? LayoutMetrics.compactControlHeight : LayoutMetrics.controlHeight)
            .background {
                shape.fill(background)
                    .overlay { shape.fill(commit && pressed ? pressTint.opacity(0.12) : Color.clear) }
            }
            .overlay {
                shape.strokeBorder(edge, lineWidth: increasedContrast && pressed ? 2 : 1)
                    .allowsHitTesting(false)
            }
            // Keep the full action target around the quieter message-panel bezel.
            .frame(minWidth: compact ? 48 : nil, minHeight: LayoutMetrics.controlHeight)
            .contentShape(Rectangle())
            .contentShape(.focusEffect, shape)
            .onHover { hovered = interactive && $0 }
            .onDisappear { hovered = false }
            .onChange(of: interactive) { _, available in
                if !available { hovered = false }
            }
            .controlMotion(hovered: highlighted, pressed: pressed)
            .opacity(enabled ? 1 : 0.5)
    }
}
