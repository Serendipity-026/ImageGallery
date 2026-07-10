//
//  MainWindowKeyboardShortcuts.swift
//  ImageGallery
//
//  Global command-key shortcuts for the main window.
//

import SwiftUI

struct KeyboardShortcutsConfig {
    var onImport: () -> Void = {}
    var onNewFolder: () -> Void = {}
    var onResetFilters: () -> Void = {}
    var onCopy: () -> Void = {}
    var onToggleSortDirection: () -> Void = {}
    var onToggleSidebar: () -> Void = {}
    var onSetRating: (Int) -> Void = { _ in }
}

extension View {
    func contentKeyboardShortcuts(config: KeyboardShortcutsConfig) -> some View {
        @ViewBuilder
        func makeRatingButtons() -> some View {
            ForEach(RatingShortcuts.routes, id: \.rating) { route in
                Button("") { config.onSetRating(route.rating) }
                    .keyboardShortcut(route.key, modifiers: route.modifiers)
                    .hidden()
            }
        }

        return background {
            Group {
                Button("") { config.onImport() }
                    .keyboardShortcut("o", modifiers: .command)
                    .hidden()
                Button("") { config.onNewFolder() }
                    .keyboardShortcut("n", modifiers: .command)
                    .hidden()
                Button("") { config.onResetFilters() }
                    .keyboardShortcut("r", modifiers: .command)
                    .hidden()
                Button("") { config.onCopy() }
                    .keyboardShortcut("c", modifiers: .command)
                    .hidden()
                Button("") { config.onToggleSortDirection() }
                    .keyboardShortcut("s", modifiers: [.command, .shift])
                    .hidden()
                Button("") { config.onToggleSidebar() }
                    .keyboardShortcut("\\", modifiers: [.command])
                    .hidden()

                makeRatingButtons()
            }
        }
    }
}
