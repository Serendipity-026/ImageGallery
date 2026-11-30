import Foundation
import SwiftUI

struct MainWindowInputActions {
    let canMoveSelection: Bool
    let hasSelection: Bool

    let delete: () -> Void
    let moveSelection: (GridSelectionMove) -> Void
    let escape: () -> Void
    let selectAll: () -> Void
    let zoomIn: () -> Void
    let zoomOut: () -> Void
    let resetZoom: () -> Void
    let export: () -> Void
    let returnKey: () -> Void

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
            bodyActions: configuration.actions,
            photoDetailCommands: configuration.presentation.photoDetailCommands
        )
    }

    @MainActor
    static func make(
        model: ContentViewModel,
        selection: SelectionState,
        bodyActions: MainWindowBodyActions,
        photoDetailCommands: Binding<PhotoDetailCommandTokens>
    ) -> Self {
        Self(
            canMoveSelection: !model.grid.visiblePhotos.isEmpty,
            hasSelection: !selection.isEmpty,
            delete: bodyActions.onDelete,
            moveSelection: { model.grid.moveSelection($0) },
            escape: {
                if model.grid.immersivePhotoID != nil {
                    // 走 commandTokens.dismiss → PhotoDetailView.onDismiss → exitViewer，
                    // 触发共享元素反向转场；直接 exitImmersive 会绕过转场，瞬切。
                    photoDetailCommands.wrappedValue.dismiss += 1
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
            copy: bodyActions.onCopy
        )
    }
}
