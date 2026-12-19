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
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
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
        let shape = RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
        let commit = emphasis == .commit
        let pressed = enabled && configuration.isPressed
        let highlighted = enabled && hovered
        let background = commit ? InkPalette.link : (pressed ? Surface.pressed : Surface.chrome)
        let edge: Color = if pressed {
            foreground
        } else if increasedContrast || highlighted {
            commit ? Surface.textPrimary : Surface.textSecondary
        } else {
            commit ? .clear : Surface.separator
        }

        configuration.label
            .font(commit ? Typography.body.weight(.medium) : Typography.body)
            .foregroundStyle(foreground)
            .padding(.horizontal, Spacing.md)
            .frame(minHeight: LayoutMetrics.controlHeight)
            .background(background, in: shape)
            .overlay {
                shape.strokeBorder(edge, lineWidth: pressed ? 2 : 1)
                    .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .onHover { hovered = $0 }
            .controlMotion(hovered: highlighted, pressed: pressed)
            .opacity(enabled ? 1 : 0.5)
    }
}
