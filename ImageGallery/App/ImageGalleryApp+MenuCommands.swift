//
//  ImageGalleryApp+MenuCommands.swift
//  ImageGallery
//
//  V6.157 (UI refactor 15/?): 恢复 V6.142 误删的 4 个 menu 辅助 struct
//    V6.142 抽 AppDelegate 到 3 file 时连带误删 .commands 闭包内 4 个 View struct:
//    RecentPhotosMenu / NavigateMenuItems / UndoRedoMenuButtons
//    (原 L531-642, 112 行, 4 个 struct)
//    App body .commands 调它们 (File > Open Recent / Navigate / Edit > Undo-Redo)
//    缺则报 "Cannot find 'X' in scope" 4 处 (L207/287/290/336)
//    修: 4 struct 抽 ImageGalleryApp+MenuCommands.swift (跟 V6.142 抽 AppDelegate 范式一致)
//    RecentPhotosMenu 用 RecentPhotosStore.shared (V6.11 起已存 ImageGallery/RecentPhotosStore.swift)
//    UndoRedoMenuButtons 走 FocusedValueKey 已存 ImageGalleryUndoManager.swift (L219)
//    0 业务代码改动, 0 视觉/行为变化
//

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

/// V4.36.x: File 菜单——Open Recent（macOS 标准子菜单）
///   显示最近 20 个导入的照片 URL
///   点击 → NSWorkspace.activateFileViewerSelecting 在 Finder 中揭示
/// V6.11: @ObservedObject + ObservableObject 包装 → @State + @Observable 直持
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

/// V4.37.2: 上一张/下一张菜单项——⌘[ / ⌘]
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

/// V4.7.0 NEW: Undo/Redo Edit menu 集成
///   CommandGroup(replacing: .undoRedo) 替换系统默认 Undo/Redo（macOS 标准位置）
///   之前 ⌘Z/⌘⇧Z 由 ContentKeyboardShortcuts.swift 里的 hidden Button 处理
///   现在用 .keyboardShortcut 绑到菜单项——系统接管，原 hidden Button 移除
/// V6.62 (P4.14): 删 commented-out RecentPhotosStoreObservable class (-32 LOC dead code)
///   之前 V4.36.x 加, V6.11 升级 @Observable 后注释保留 — 现在直接删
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
