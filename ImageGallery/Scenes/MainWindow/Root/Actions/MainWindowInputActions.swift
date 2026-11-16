import Foundation

struct MainWindowInputActions {
    let canMoveSelection: Bool
    let hasSelection: Bool
    let hasSelectedPhoto: Bool

    let delete: () -> Void
    let moveSelection: (GridSelectionMove) -> Void
    let escape: () -> Void
    let selectAll: () -> Void
    let zoomIn: () -> Void
    let zoomOut: () -> Void
    let resetZoom: () -> Void
    let export: () -> Void
    let returnKey: () -> Void
    let space: () -> Void

    let copy: () -> Void
}

extension MainWindowInputActions {
    @MainActor
    static func make(
        from configuration: MainWindowModifierConfiguration
    ) -> Self {
        make(
            model: configuration.core.model,
            selection: configuration.state.selection,
            bodyActions: configuration.actions
        )
    }

    @MainActor
    static func make(
        model: ContentViewModel,
        selection: SelectionState,
        bodyActions: MainWindowBodyActions
    ) -> Self {
        Self(
            canMoveSelection: !model.grid.visiblePhotos.isEmpty,
            hasSelection: !selection.isEmpty,
            hasSelectedPhoto: model.grid.singleSelectedPhoto != nil,
            delete: bodyActions.onDelete,
            moveSelection: { model.grid.moveSelection($0) },
            escape: {
                if model.grid.immersivePhotoID != nil {
                    model.grid.exitImmersive()
                } else {
                    bodyActions.onSelectionEscape()
                }
            },
            selectAll: bodyActions.onSelectAll,
            zoomIn: bodyActions.onZoomIn,
            zoomOut: bodyActions.onZoomOut,
            resetZoom: bodyActions.onResetZoom,
            export: bodyActions.onExport,
            returnKey: bodyActions.onReturn,
            space: bodyActions.onSpace,
            copy: bodyActions.onCopy
        )
    }
}
