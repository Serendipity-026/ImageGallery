//
//  MainWindowGridInputModifiers.swift
//  ImageGallery
//
//  Keyboard and focus handling for the photo grid.
//

import AppKit
import SwiftUI

extension View {
    func gridInputHandling(
        actions: MainWindowInputActions,
        browsingDisk: Bool
    ) -> some View {
        self
            .onDeleteCommand(perform: browsingDisk ? nil : actions.delete)
            // Participate in the AppKit responder chain instead of installing
            // global hidden-button shortcuts. NSTextView handles these first
            // while editing; the photo surface handles them when it has focus.
            .onCommand(#selector(NSText.copy(_:)), perform: browsingDisk ? nil : actions.copy)
            .onCommand(#selector(NSText.selectAll(_:)), perform: browsingDisk ? nil : actions.selectAll)
            .focusable()
            .onKeyPress(.leftArrow) { MainWindowGridKeyDispatch.move(.left, actions: actions) }
            .onKeyPress(.rightArrow) { MainWindowGridKeyDispatch.move(.right, actions: actions) }
            .modifier(VerticalNavigationHandler(actions: actions))
            .modifier(GridEscapeHandler(actions: actions))
            // Space used to raise the system Quick Look panel. That binding is
            // gone, so claim the key here and do nothing: letting it fall
            // through would end in AppKit's unhandled-key alert.
            .onKeyPress(.space) {
                guard !browsingDisk, !MainWindowKeyboardFocusPolicy.isTextInputActive else { return .ignored }
                return .handled
            }
            .onKeyPress(.return) {
                guard !browsingDisk, !MainWindowKeyboardFocusPolicy.isTextInputActive else { return .ignored }
                guard actions.hasSelection else { return .ignored }
                actions.returnKey()
                return .handled
            }
    }
}

/// The outer grid handler can receive arrows before the focused sidebar.
private struct VerticalNavigationHandler: ViewModifier {
    let actions: MainWindowInputActions
    @FocusedValue(\.sidebarMove) private var moveSidebar

    func body(content: Content) -> some View {
        content
            .onKeyPress(.upArrow) { move(-1) }
            .onKeyPress(.downArrow) { move(1) }
    }

    private func move(_ offset: Int) -> KeyPress.Result {
        guard !MainWindowKeyboardFocusPolicy.controlOwnsArrowKeys else { return .ignored }
        if let moveSidebar {
            moveSidebar(offset)
            return .handled
        }
        return MainWindowGridKeyDispatch.move(offset < 0 ? .up : .down, actions: actions)
    }
}

struct FilterInspectorPresentedKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = value || nextValue()
    }
}

private struct GridEscapeHandler: ViewModifier {
    let actions: MainWindowInputActions
    @State private var filterPresented = false

    func body(content: Content) -> some View {
        content
            .onPreferenceChange(FilterInspectorPresentedKey.self) { filterPresented = $0 }
            .onKeyPress(.escape) {
                // Defer to the inspector's cancel action even with selected photos.
                guard !filterPresented, actions.hasSelection,
                      !MainWindowKeyboardFocusPolicy.isTextInputActive else { return .ignored }
                actions.escape()
                return .handled
            }
    }
}

/// Window-level directional keys reuse the grid's own movement rules. Stated
/// once so the text-input guard and the "nothing to navigate" case cannot
/// drift between the four arrows, and so Up/Down move by a full row here too
/// instead of doing nothing.
@MainActor
enum MainWindowGridKeyDispatch {
    static func move(
        _ direction: GridSelectionMove,
        actions: MainWindowInputActions
    ) -> KeyPress.Result {
        guard !MainWindowKeyboardFocusPolicy.controlOwnsArrowKeys else { return .ignored }
        guard actions.canMoveSelection else { return .ignored }
        actions.moveSelection(direction)
        return .handled
    }
}
