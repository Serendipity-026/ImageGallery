//
//  ImageGalleryApp+MenuCommands.swift
//  ImageGallery
//
//  Helper views used by the app's command menus.

import SwiftUI

struct FocusedMainWindowCommandButton: View {
    @FocusedValue(\.mainWindowActions) private var actions

    let title: String
    let isEnabled: @MainActor (MainWindowFocusedActions) -> Bool
    let perform: @MainActor (MainWindowFocusedActions) -> Void

    init(
        title: String,
        isEnabled: @escaping @MainActor (MainWindowFocusedActions) -> Bool = { _ in true },
        perform: @escaping @MainActor (MainWindowFocusedActions) -> Void
    ) {
        self.title = title
        self.isEnabled = isEnabled
        self.perform = perform
    }

    var body: some View {
        Button(title) {
            if let actions {
                perform(actions)
            }
        }
        .disabled(commandDisabled)
    }

    private var commandDisabled: Bool {
        guard let actions else { return true }
        return !isEnabled(actions)
    }
}

/// File > Open Recent menu.
struct RecentPhotosMenu: View {
    @State private var store = RecentPhotosStore.shared

    var body: some View {
        Group {
            if store.urls.isEmpty {
                Text(Copy.noRecentFiles)
            } else {
                ForEach(Array(store.urls.enumerated()), id: \.element) { index, url in
                    Button {
                        store.revealInFinder(url)
                    } label: {
                        Text(Copy.recentFile(index: index + 1, filename: url.lastPathComponent))
                    }
                }
                Divider()
                Button(Copy.clearMenu) {
                    store.clear()
                }
            }
        }
    }
}

/// Previous/next photo commands.
struct NavigateMenuItems: View {
    @FocusedValue(\.mainWindowActions) private var actions

    var body: some View {
        Button(Copy.previousPhoto) {
            actions?.previousPhoto()
        }
        .keyboardShortcut("[", modifiers: .command)
        .disabled(actions?.canPreviousPhoto != true)
        Button(Copy.nextPhoto) {
            actions?.nextPhoto()
        }
        .keyboardShortcut("]", modifiers: .command)
        .disabled(actions?.canNextPhoto != true)
    }
}

struct AddToAlbumMenuItems: View {
    @FocusedValue(\.mainWindowActions) private var actions

    var body: some View {
        Menu {
            Button {
                actions?.addToAlbum(nil)
            } label: {
                Label(Copy.removeFromFolder, systemImage: IconNames.tray)
            }
            .disabled(actions?.canAddToAlbum != true)

            if let items = actions?.albumMenuItems, !items.isEmpty {
                Divider()
                ForEach(items) { item in
                    Button {
                        actions?.addToAlbum(item.id)
                    } label: {
                        Label(item.name, systemImage: item.iconName)
                    }
                    .disabled(actions?.canAddToAlbum != true)
                }
            }
        } label: {
            Label(Copy.addToAlbum, systemImage: IconNames.folder)
        }
        .disabled(actions?.canAddToAlbum != true)
    }
}

/// Undo/Redo Edit menu commands in the macOS standard location.
struct UndoRedoMenuButtons: View {
    @FocusedValue(\.imageGalleryUndoManager) private var undoManager

    var body: some View {
        // 撤销——label 动态化（"撤销" + 最近 action 描述）
        Button(undoLabel) {
            undoManager?.undo()
        }
        .keyboardShortcut("z", modifiers: .command)
        .disabled(undoManager?.canUndo != true)

        // 重做——label 动态化（"重做" + 最近 action 描述）
        Button(redoLabel) {
            undoManager?.redo()
        }
        .keyboardShortcut("z", modifiers: [.command, .shift])
        .disabled(undoManager?.canRedo != true)
    }

    /// "撤销 <action>"——无 action 时仅 "撤销"
    private var undoLabel: String {
        guard let desc = undoManager?.undoDescription, !desc.isEmpty else { return Copy.undo }
        return Copy.undoWithAction(desc)
    }

    /// "重做 <action>"——无 action 时仅 "重做"
    private var redoLabel: String {
        guard let desc = undoManager?.redoDescription, !desc.isEmpty else { return Copy.redo }
        return Copy.redoWithAction(desc)
    }
}
