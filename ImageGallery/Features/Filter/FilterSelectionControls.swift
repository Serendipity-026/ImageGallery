import SwiftUI

extension View {
    func filterCheckbox() -> some View {
        toggleStyle(.checkbox)
            .controlSize(.small)
            .tint(InkPalette.link)
            .frame(minHeight: PhotosChromeRhythm.panelActionHeight)
    }
}

struct TagMatchPicker: View {
    @Binding var mode: TagMatchMode
    var bundle = Bundle.main
    @FocusState private var focused: Bool
    @Environment(\.isEnabled) private var enabled

    var body: some View {
        Picker("", selection: Binding(
            get: { mode },
            set: { mode = $0; focused = true }
        )) {
            Text(String(localized: "filterTagMatchAny", defaultValue: "任一标签", bundle: bundle)).tag(TagMatchMode.any)
            Text(String(localized: "filterTagMatchAll", defaultValue: "全部标签", bundle: bundle)).tag(TagMatchMode.all)
        }
        .labelsHidden()
        .pickerStyle(.radioGroup)
        .controlSize(.small)
        .tint(InkPalette.link)
        .focused($focused)
        .onKeyPress(.upArrow) { select(.any) }
        .onKeyPress(.downArrow) { select(.all) }
        .accessibilityLabel(String(localized: "filterTagMatchMode", defaultValue: "标签匹配方式", bundle: bundle))
        .accessibilityIdentifier("filterTagMatchMode")
    }

    private func select(_ option: TagMatchMode) -> KeyPress.Result {
        guard enabled && focused else { return .ignored }
        mode = option
        return .handled
    }
}
