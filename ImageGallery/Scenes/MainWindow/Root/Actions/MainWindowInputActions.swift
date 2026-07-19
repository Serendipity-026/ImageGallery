import Foundation

struct MainWindowInputActions {
    let canPrev: Bool
    let canNext: Bool
    let hasSelection: Bool
    let hasSelectedPhoto: Bool

    let delete: () -> Void
    let prev: () -> Void
    let next: () -> Void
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
            canPrev: model.grid.canPrev,
            canNext: model.grid.canNext,
            hasSelection: !selection.isEmpty,
            hasSelectedPhoto: model.grid.singleSelectedPhoto != nil,
            delete: bodyActions.onDelete,
            prev: bodyActions.onPrev,
            next: bodyActions.onNext,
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
