import AppKit
import Combine
import SwiftUI

/// Tracks whether the last interaction was a key press or a pointer click, so
/// the custom sidebar focus indicator only appears for keyboard navigation.
private final class SidebarFocusModality: ObservableObject {
    static let shared = SidebarFocusModality()

    @Published private(set) var isKeyboard = false

    private var monitors: [Any] = []

    private init() {
        if let key = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: { [weak self] event in
            if let self, self.isKeyboard != true { self.isKeyboard = true }
            return event
        }) {
            monitors.append(key)
        }
        let pointerEvents: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseUp, .rightMouseDown]
        if let mouse = NSEvent.addLocalMonitorForEvents(matching: pointerEvents, handler: { [weak self] event in
            if let self, self.isKeyboard != false { self.isKeyboard = false }
            return event
        }) {
            monitors.append(mouse)
        }
    }
}

private struct SidebarFocusKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var sidebarKeyboardFocused: Bool {
        get { self[SidebarFocusKey.self] }
        set { self[SidebarFocusKey.self] = newValue }
    }
}

struct SidebarMoveKey: FocusedValueKey {
    typealias Value = (Int) -> Void
}

extension FocusedValues {
    var sidebarMove: SidebarMoveKey.Value? {
        get { self[SidebarMoveKey.self] }
        set { self[SidebarMoveKey.self] = newValue }
    }
}

/// Arrow-key selection for a custom sidebar column. The column itself owns
/// focus; rows are plain buttons so tabbing does not stop on every item.
struct SidebarKeyboardNavigation<Selection: Hashable>: ViewModifier {
    let selection: Binding<Selection?>
    let order: [Selection]
    let focus: FocusState<Bool>.Binding
    var onSelect: (Selection) -> Void = { _ in }

    @ObservedObject private var modality = SidebarFocusModality.shared

    func body(content: Content) -> some View {
        content
            .environment(\.sidebarKeyboardFocused, focus.wrappedValue && modality.isKeyboard)
            .focusable()
            .focused(focus)
            .focusedValue(\.sidebarMove, move(by:))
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
