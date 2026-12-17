import SwiftUI

/// The visual emphasis of an action in a settings form. Call sites choose the
/// role explicitly so an operation row cannot accidentally promote every
/// button it contains to the same importance.
enum FormActionEmphasis {
    case primary
    case secondary
    case replacement
}

struct FormActionButton: View {
    let title: String
    let emphasis: FormActionEmphasis
    let action: () -> Void

    init(
        _ title: String,
        emphasis: FormActionEmphasis,
        action: @escaping () -> Void
    ) {
        self.title = title
        self.emphasis = emphasis
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
        }
        .buttonStyle(FormActionButtonStyle(emphasis: emphasis))
    }
}

struct FormActionButtonStyle: ButtonStyle {
    let emphasis: FormActionEmphasis
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var hovered = false

    private var increasedContrast: Bool { contrast == .increased || increaseContrastOverride }

    private var foreground: Color {
        switch emphasis {
        case .primary: Surface.textPrimary
        case .secondary: increasedContrast ? Surface.textPrimary : InkPalette.link
        case .replacement: InkPalette.replacement
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typography.body)
            .foregroundStyle(foreground)
            .padding(.horizontal, 10)
            .frame(minHeight: LayoutMetrics.controlHeight)
            .background(enabled && configuration.isPressed ? Surface.pressed : Surface.chrome,
                        in: RoundedRectangle(cornerRadius: Radius.md))
            .overlay {
                RoundedRectangle(cornerRadius: Radius.md)
                    .strokeBorder(increasedContrast || (enabled && hovered) ? Surface.textSecondary : Surface.separator, lineWidth: 1)
            }
            .contentShape(Rectangle())
            .onHover { hovered = $0 }
            .controlMotion(hovered: hovered, pressed: configuration.isPressed)
            .opacity(enabled ? 1 : 0.5)
    }
}
