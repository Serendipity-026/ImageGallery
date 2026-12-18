import SwiftUI

extension View {
    /// Pass the owner's focus binding when editing also controls shortcuts or commits.
    func formField(focus: FocusState<Bool>.Binding? = nil, expanded: Bool = false,
                   error: String? = nil) -> some View {
        modifier(FormFieldStyle(externalFocus: focus, expanded: expanded, error: error))
    }
}

/// The native search field owns its responder chain and supplies its own focus state.
struct FieldSurface: ViewModifier {
    let focused: Bool
    var invalid = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var hovered = false

    func body(content: Content) -> some View {
        let active = enabled && focused
        let strong = contrast == .increased || increaseContrastOverride
        let shape = RoundedRectangle(cornerRadius: Radius.sm, style: .continuous)
        let idle = strong || (enabled && hovered) ? Surface.textPrimary : Surface.textSecondary
        let edge = invalid ? InkPalette.errorInk : (active ? InkPalette.link : idle)
        return content
            .background(Surface.contentCanvas, in: shape)
            .overlay {
                shape.strokeBorder(edge, lineWidth: active ? (strong ? 3 : 2) : 1)
                    .allowsHitTesting(false)
            }
            .onHover { hovered = $0 }
            .controlMotion(hovered: hovered)
            .opacity(enabled ? 1 : 0.55)
    }
}

private struct FormFieldStyle: ViewModifier {
    let externalFocus: FocusState<Bool>.Binding?
    let expanded: Bool
    let error: String?
    @FocusState private var localFocus: Bool
    @Environment(\.isEnabled) private var enabled

    func body(content: Content) -> some View {
        let focus = externalFocus ?? $localFocus
        VStack(alignment: .leading, spacing: Spacing.xs) {
            content
                .textFieldStyle(.plain)
                .focused(focus)
                .font(Typography.panelFieldValue)
                .foregroundStyle(Surface.textPrimary)
                .padding(.horizontal, Spacing.sm)
                .padding(.vertical, expanded ? Spacing.sm : Spacing.xs)
                .frame(maxWidth: .infinity, minHeight: expanded ? 72 : LayoutMetrics.controlHeight,
                       alignment: expanded ? .topLeading : .leading)
                .modifier(FieldSurface(focused: focus.wrappedValue, invalid: error != nil))
                .contentShape(Rectangle())
                .onTapGesture { if enabled { focus.wrappedValue = true } }
            if let error {
                Label(error, systemImage: IconNames.exclamationmarkTriangleFill)
                    .font(Typography.caption)
                    .foregroundStyle(InkPalette.errorInk)
                    .lineSpacing(Spacing.xxs)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
