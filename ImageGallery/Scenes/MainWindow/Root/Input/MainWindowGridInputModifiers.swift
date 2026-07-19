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
        actions: MainWindowInputActions
    ) -> some View {
        self
            .onDeleteCommand(perform: actions.delete)
            // Participate in the AppKit responder chain instead of installing
            // global hidden-button shortcuts. NSTextView handles these first
            // while editing; the photo surface handles them when it has focus.
            .onCommand(#selector(NSText.copy(_:)), perform: actions.copy)
            .onCommand(#selector(NSText.selectAll(_:)), perform: actions.selectAll)
            .focusable()
            .onKeyPress(.leftArrow) {
                guard !isMainWindowTextInputActive else { return .ignored }
                if actions.canPrev { actions.prev() }
                return .handled
            }
            .onKeyPress(.rightArrow) {
                guard !isMainWindowTextInputActive else { return .ignored }
                if actions.canNext { actions.next() }
                return .handled
            }
            .onKeyPress(.escape) {
                guard !isMainWindowTextInputActive else { return .ignored }
                if actions.hasSelection {
                    actions.escape()
                    return .handled
                }
                return .ignored
            }
            .onKeyPress(.space) {
                guard !isMainWindowTextInputActive else { return .ignored }
                if actions.hasSelectedPhoto {
                    actions.space()
                    return .handled
                }
                return .ignored
            }
            .onKeyPress(.return) {
                guard !isMainWindowTextInputActive else { return .ignored }
                guard actions.hasSelection else { return .ignored }
                actions.returnKey()
                return .handled
            }
    }
}

/// SwiftUI text controls use AppKit's field editor (`NSTextView`) as the first
/// responder. Grid shortcuts live above the Library and Viewer, so they must
/// explicitly yield while any text control owns keyboard input.
@MainActor
private var isMainWindowTextInputActive: Bool {
    guard let responder = NSApp.keyWindow?.firstResponder else { return false }
    return responder is NSTextView || responder is NSTextField
}
