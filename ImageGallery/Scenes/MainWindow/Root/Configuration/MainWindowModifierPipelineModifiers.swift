//
//  MainWindowModifierPipelineModifiers.swift
//  ImageGallery
//
//  Main-window modifier pipeline. This file intentionally stays thin:
//  it receives a MainWindowModifierConfiguration and applies lifecycle,
//  input, dialog, chrome, presentation, and data-sync modifiers in order.
//

import SwiftUI

extension View {
    @MainActor
    func contentBodyModifiers(
        _ configuration: MainWindowModifierConfiguration
    ) -> some View {
        let pipeline = MainWindowModifierPipelineFactory.make(from: configuration)

        return self
            .appLifecycleHooks(
                sidebarSelection: configuration.state.sidebarSelection,
                viewModeRaw: configuration.core.settings.viewModeRaw,
                actions: pipeline.lifecycleActions
            )
            .gridInputHandling(
                actions: pipeline.inputActions,
                browsingDisk: configuration.state.sidebarSelection?.isDiskFolder == true
            )
            .batchActionDialogs(
                configuration: pipeline.dialogConfiguration
            )
            .exposeUndoManager(configuration.presentation.undoManager)
            .mainWindowPresentation(pipeline.presentationConfiguration)
            .mainWindowDataSync(pipeline.dataSyncConfiguration)
    }
}
