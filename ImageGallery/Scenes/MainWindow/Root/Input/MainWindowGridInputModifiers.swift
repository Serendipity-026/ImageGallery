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
                guard !MainWindowKeyboardFocusPolicy.isTextInputActive else { return .ignored }
                if actions.canPrev { actions.prev() }
                return .handled
            }
            .onKeyPress(.rightArrow) {
                guard !MainWindowKeyboardFocusPolicy.isTextInputActive else { return .ignored }
                if actions.canNext { actions.next() }
                return .handled
            }
            .onKeyPress(.escape) {
                guard !MainWindowKeyboardFocusPolicy.isTextInputActive else { return .ignored }
                if actions.hasSelection {
                    actions.escape()
                    return .handled
                }
                return .ignored
            }
            .onKeyPress(.space) {
                guard !MainWindowKeyboardFocusPolicy.isTextInputActive else { return .ignored }
                if actions.hasSelectedPhoto {
                    actions.space()
                    return .handled
                }
                return .ignored
            }
            .onKeyPress(.return) {
                guard !MainWindowKeyboardFocusPolicy.isTextInputActive else { return .ignored }
                guard actions.hasSelection else { return .ignored }
                actions.returnKey()
                return .handled
            }
    }
}
