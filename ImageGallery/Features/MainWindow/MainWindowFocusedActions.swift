//
//  MainWindowFocusedActions.swift
//  ImageGallery
//
//  Window-scoped command actions exposed from ContentView to SwiftUI commands.
//

import SwiftUI

// swift6-mode-scan: ignore sendable_struct_missing V6.460.1 Sendable 标注已加 (@MainActor struct 自动 derive, Swift 5.10+ 范式; 内部 closure 跨域通过 await 走 main-actor hop)
@MainActor
struct MainWindowFocusedActions: Sendable {
    var importPhotos: () -> Void
    var newFolder: () -> Void
    var batchRename: () -> Void
    var share: () -> Void
    var emptyTrash: () -> Void
    var selectAll: () -> Void
    var deselectAll: () -> Void
    var speakSelection: () -> Void
    var markup: () -> Void
    var previousPhoto: () -> Void
    var nextPhoto: () -> Void
    var toggleInspector: () -> Void
    var rotateLeft: () -> Void
    var rotateRight: () -> Void
    var toggleSortDirection: () -> Void
    var clearRating: () -> Void
}

private struct MainWindowFocusedActionsKey: FocusedValueKey {
    typealias Value = MainWindowFocusedActions
}

extension FocusedValues {
    var mainWindowActions: MainWindowFocusedActions? {
        get { self[MainWindowFocusedActionsKey.self] }
        set { self[MainWindowFocusedActionsKey.self] = newValue }
    }
}

extension View {
    func exposeMainWindowActions(_ actions: MainWindowFocusedActions) -> some View {
        focusedSceneValue(\.mainWindowActions, actions)
    }
}
