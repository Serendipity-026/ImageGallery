import SwiftUI

struct MainWindowLifecycleActions {
    let appear: () -> Void
    let disappear: () -> Void
    let sidebarSelectionChange: (SidebarSelection?) -> Void
}

extension MainWindowLifecycleActions {
    @MainActor
    static func make(
        from configuration: MainWindowModifierConfiguration
    ) -> Self {
        make(
            model: configuration.core.model,
            hasPurgedExpiredTrash: configuration.state.hasPurgedExpiredTrash,
            bodyActions: configuration.actions
        )
    }

    @MainActor
    static func make(
        model: ContentViewModel,
        hasPurgedExpiredTrash: Binding<Bool>,
        bodyActions: MainWindowBodyActions
    ) -> Self {
        Self(
            appear: {
                if let restored = bodyActions.onRestoreSelection() {
                    model.applyLaunchRestoredSelection(restored)
                }
                if !hasPurgedExpiredTrash.wrappedValue {
                    hasPurgedExpiredTrash.wrappedValue = true
                    bodyActions.onPurgeExpiredTrashOnStartup()
                }
                bodyActions.onCheckStorage()
                bodyActions.onConsumePendingPhotoId()
                bodyActions.onCheckLegacyMigrationFailed()
            },
            disappear: {
                model.fileAvailability.stopLifecycleResources()
            },
            sidebarSelectionChange: { newSelection in
                _ = bodyActions.onSerializeSidebarSelection(newSelection)
                bodyActions.onClearSelectionOnFilterChange()
                let shouldRecordHistory = model.shouldRecordSidebarHistoryChange(newSelection)
                if !model.navigationSession.isNavigating, shouldRecordHistory {
                    model.pushSidebarHistory(newSelection)
                }
            }
        )
    }
}
