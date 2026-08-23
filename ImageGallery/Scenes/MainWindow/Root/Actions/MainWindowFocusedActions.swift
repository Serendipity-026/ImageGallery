//
//  MainWindowFocusedActions.swift
//  ImageGallery
//
//  Window-scoped command actions exposed from ContentView to SwiftUI commands.
//

import SwiftUI

struct MainWindowAlbumCommandItem: Identifiable, Equatable, Sendable {
    enum MembershipState: Equatable, Sendable {
        case none
        case some
        case all
    }

    let id: UUID
    let name: String
    let iconName: String
    let membershipState: MembershipState
}

// swift6-mode-scan: ignore sendable_struct_missing
// Focused command actions are main-actor UI closures exposed through SwiftUI's
// focused values, so command dispatch hops back to the main actor before use.
@MainActor
struct MainWindowFocusedActions: Sendable {
    var importPhotos: () -> Void
    var exportPhotos: () -> Void
    var focusSearch: () -> Void
    var openRecentPhoto: (URL) -> Void
    var newFolder: () -> Void
    var newTag: () -> Void
    var batchRename: () -> Void
    var share: () -> Void
    var emptyTrash: () -> Void
    var deletePhotos: () -> Void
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
    var setAlbumMembership: (UUID, Bool) -> Void
    var zoomIn: () -> Void
    var zoomOut: () -> Void
    var resetZoom: () -> Void
    var actualSize: () -> Void
    var resetFilters: () -> Void
    var setRating: (Int) -> Void
    var toggleSortDirection: () -> Void
    var clearRating: () -> Void

    var canBatchRename: Bool
    var canExport: Bool
    var canShare: Bool
    var canFocusSearch: Bool
    var canEmptyTrash: Bool
    var canDelete: Bool
    var canDeselectAll: Bool
    var canSpeakSelection: Bool
    var canMarkup: Bool
    var canPreviousPhoto: Bool
    var canNextPhoto: Bool
    var canToggleInspector: Bool
    var canRotate: Bool
    var canRevealInFinder: Bool
    var canFavorite: Bool
    var favoriteActionTitle: String
    var canAddToAlbum: Bool
    var canZoomIn: Bool
    var canZoomOut: Bool
    var canResetZoom: Bool
    var canActualSize: Bool
    var canSetRating: Bool
    var canClearRating: Bool
    var albumMenuItems: [MainWindowAlbumCommandItem]
}

enum MainWindowZoomAvailability {
    @MainActor
    static func resolve(thumbnailSize: CGFloat, isViewer: Bool) -> (zoomIn: Bool, zoomOut: Bool, reset: Bool) {
        if isViewer {
            return (true, true, true)
        }
        return (
            ThumbnailDensity.larger(than: thumbnailSize) != nil,
            ThumbnailDensity.smaller(than: thumbnailSize) != nil,
            ThumbnailSizingPolicy.clamp(thumbnailSize) != ThumbnailSizingPolicy.defaultSize
        )
    }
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
