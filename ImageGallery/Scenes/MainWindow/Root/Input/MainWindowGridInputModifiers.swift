//
//  MainWindowGridInputModifiers.swift
//  ImageGallery
//
//  Keyboard and focus handling for the photo grid.
//

import SwiftUI

extension View {
    func gridInputHandling(
        actions: MainWindowInputActions
    ) -> some View {
        self
            .onDeleteCommand(perform: actions.delete)
            .focusable()
            .onKeyPress(.leftArrow) {
                if actions.canPrev { actions.prev() }
                return .handled
            }
            .onKeyPress(.rightArrow) {
                if actions.canNext { actions.next() }
                return .handled
            }
            .onKeyPress(.escape) {
                if actions.hasSelection {
                    actions.escape()
                    return .handled
                }
                return .ignored
            }
            .onKeyPress(.space) {
                if actions.hasSelectedPhoto {
                    actions.space()
                    return .handled
                }
                return .ignored
            }
            .onKeyPress("a", phases: .down) { press in
                if press.modifiers.contains(EventModifiers.command) {
                    actions.selectAll()
                    return .handled
                }
                return .ignored
            }
            .onKeyPress("+", phases: .down) { press in
                if press.modifiers.contains(EventModifiers.command) {
                    actions.zoomIn()
                    return .handled
                }
                return .ignored
            }
            .onKeyPress("-", phases: .down) { press in
                if press.modifiers.contains(EventModifiers.command) {
                    actions.zoomOut()
                    return .handled
                }
                return .ignored
            }
            .onKeyPress("0", phases: .down) { press in
                if press.modifiers.contains(EventModifiers.command) {
                    actions.resetZoom()
                    return .handled
                }
                return .ignored
            }
            .onKeyPress("e", phases: .down) { press in
                if press.modifiers.contains(EventModifiers.command) {
                    actions.export()
                    return .handled
                }
                return .ignored
            }
            .onKeyPress(.return) {
                guard actions.hasSelection else { return .ignored }
                actions.returnKey()
                return .handled
            }
            .onKeyPress("[", phases: .down) { press in
                if press.modifiers.contains(EventModifiers.command) {
                    if actions.canPrev { actions.prev() }
                    return .handled
                }
                return .ignored
            }
            .onKeyPress("]", phases: .down) { press in
                if press.modifiers.contains(EventModifiers.command) {
                    if actions.canNext { actions.next() }
                    return .handled
                }
                return .ignored
            }
    }
}
