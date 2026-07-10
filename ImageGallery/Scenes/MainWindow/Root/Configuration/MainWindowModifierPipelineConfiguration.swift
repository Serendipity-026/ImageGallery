import SwiftUI

struct MainWindowModifierPipelineConfiguration {
    let lifecycleActions: MainWindowLifecycleActions
    let inputActions: MainWindowInputActions
    let dialogConfiguration: MainWindowDialogConfiguration
    let presentationConfiguration: MainWindowPresentationConfiguration
    let dataSyncConfiguration: MainWindowDataSyncConfiguration
}

extension MainWindowModifierPipelineConfiguration {
    @MainActor
    static func make(
        from configuration: MainWindowModifierConfiguration
    ) -> Self {
        let model = configuration.model
        let actions = configuration.actions
        let inputActions = MainWindowInputActions.make(
            model: model,
            selection: configuration.selection,
            bodyActions: actions
        )
        let dialogConfiguration = MainWindowDialogConfiguration.make(
            model: model,
            bindableGrid: configuration.bindableGrid,
            batchDeleteTitle: configuration.batchDeleteTitle,
            duplicateDialogTitle: configuration.duplicateDialogTitle,
            bodyActions: actions
        )
        let dataSyncConfiguration = MainWindowDataSyncConfiguration(
            model: model,
            modelContext: configuration.modelContext,
            allPhotos: configuration.allPhotos,
            folders: configuration.folders,
            allTags: configuration.allTags,
            smartFolders: configuration.smartFolders,
            filterState: configuration.filterState,
            selection: configuration.selection,
            onSelectionEscape: actions.onSelectionEscape
        )

        return Self(
            lifecycleActions: .make(
                model: model,
                hasPurgedExpiredTrash: configuration.hasPurgedExpiredTrash,
                bodyActions: actions
            ),
            inputActions: inputActions,
            dialogConfiguration: dialogConfiguration,
            presentationConfiguration: .make(from: configuration),
            dataSyncConfiguration: dataSyncConfiguration
        )
    }
}
