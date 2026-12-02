import SwiftUI

/// Arrow-key selection for a custom sidebar column. The column itself owns
/// focus; rows are plain buttons so tabbing does not stop on every item.
struct SidebarKeyboardNavigation<Selection: Hashable>: ViewModifier {
    let selection: Binding<Selection?>
    let order: [Selection]
    let focus: FocusState<Bool>.Binding
    var onSelect: (Selection) -> Void = { _ in }

    func body(content: Content) -> some View {
        content
            .focusable()
            .focused(focus)
            .focusEffectDisabled()
            .onKeyPress(.downArrow) { move(by: 1); return .handled }
            .onKeyPress(.upArrow) { move(by: -1); return .handled }
            .onKeyPress(.home) { selectEdge(last: false); return .handled }
            .onKeyPress(.end) { selectEdge(last: true); return .handled }
    }

    private func move(by offset: Int) {
        guard !order.isEmpty else { return }
        let currentIndex = selection.wrappedValue.flatMap { order.firstIndex(of: $0) }
        let nextIndex: Int
        if let currentIndex {
            nextIndex = min(max(currentIndex + offset, 0), order.count - 1)
        } else {
            nextIndex = offset > 0 ? 0 : order.count - 1
        }
        select(order[nextIndex])
    }

    private func selectEdge(last: Bool) {
        guard let value = last ? order.last : order.first else { return }
        select(value)
    }

    private func select(_ value: Selection) {
        selection.wrappedValue = value
        onSelect(value)
    }
}
