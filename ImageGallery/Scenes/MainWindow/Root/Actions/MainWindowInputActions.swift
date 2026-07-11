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

    let importPhotos: () -> Void
    let newFolder: () -> Void
    let resetFilters: () -> Void
    let copy: () -> Void
    let toggleSortDirection: () -> Void
    let toggleSidebar: () -> Void
    let setRating: (Int) -> Void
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
            escape: bodyActions.onSelectionEscape,
            selectAll: bodyActions.onSelectAll,
            zoomIn: bodyActions.onZoomIn,
            zoomOut: bodyActions.onZoomOut,
            resetZoom: bodyActions.onResetZoom,
            export: bodyActions.onExport,
            returnKey: bodyActions.onReturn,
            space: bodyActions.onSpace,
            importPhotos: bodyActions.onImport,
            newFolder: bodyActions.onNewFolder,
            resetFilters: bodyActions.onResetFilters,
            copy: bodyActions.onCopy,
            toggleSortDirection: bodyActions.onToggleSortDirection,
            toggleSidebar: bodyActions.onToggleSidebar,
            setRating: bodyActions.onSetRating
        )
    }

    var keyboardShortcutsConfig: KeyboardShortcutsConfig {
        KeyboardShortcutsConfig(
            onImport: importPhotos,
            onNewFolder: newFolder,
            onResetFilters: resetFilters,
            onCopy: copy,
            onToggleSortDirection: toggleSortDirection,
            onToggleSidebar: toggleSidebar,
            onSetRating: setRating
        )
    }
}
