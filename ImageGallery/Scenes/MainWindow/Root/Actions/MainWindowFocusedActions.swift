//
//  MainWindowFocusedActions.swift
//  ImageGallery
//
//  Window-scoped command actions exposed from ContentView to SwiftUI commands.
//

import SwiftUI

struct MainWindowAlbumCommandItem: Identifiable, Equatable, Sendable {
    let id: UUID
    let name: String
    let iconName: String
}

// swift6-mode-scan: ignore sendable_struct_missing
// Focused command actions are main-actor UI closures exposed through SwiftUI's
// focused values, so command dispatch hops back to the main actor before use.
@MainActor
struct MainWindowFocusedActions: Sendable {
    var importPhotos: () -> Void
    var exportPhotos: () -> Void
    var focusSearch: () -> Void
    var newFolder: () -> Void
    var batchRename: () -> Void
    var share: () -> Void
    var emptyTrash: () -> Void
    var deletePhotos: () -> Void
    var selectAll: () -> Void
    var deselectAll: () -> Void
    var speakSelection: () -> Void
    var markup: () -> Void
    var previousPhoto: () -> Void
    var nextPhoto: () -> Void
    var toggleInspector: () -> Void
    var rotateLeft: () -> Void
    var rotateRight: () -> Void
    var revealInFinder: () -> Void
    var favoritePhotos: () -> Void
    var addToAlbum: (UUID?) -> Void
    var zoomIn: () -> Void
    var zoomOut: () -> Void
    var resetZoom: () -> Void
    var actualSize: () -> Void
    var toggleSortDirection: () -> Void
    var clearRating: () -> Void

    var canBatchRename: Bool
    var canExport: Bool
    var canShare: Bool
    var canEmptyTrash: Bool
    var canDelete: Bool
    var canSelectAll: Bool
    var canDeselectAll: Bool
    var canSpeakSelection: Bool
    var canMarkup: Bool
    var canPreviousPhoto: Bool
    var canNextPhoto: Bool
    var canToggleInspector: Bool
    var canRotate: Bool
    var canRevealInFinder: Bool
    var canFavorite: Bool
    var canAddToAlbum: Bool
    var canZoom: Bool
    var canActualSize: Bool
    var canClearRating: Bool
    var albumMenuItems: [MainWindowAlbumCommandItem]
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
