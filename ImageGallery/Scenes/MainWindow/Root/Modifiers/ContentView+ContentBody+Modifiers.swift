//
//  ContentView+ContentBody+Modifiers.swift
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
        let pipeline = MainWindowModifierPipelineConfiguration.make(from: configuration)

        return self
            .appLifecycleHooks(
                sidebarSelection: configuration.sidebarSelection,
                viewModeRaw: configuration.settings.viewModeRaw,
                actions: pipeline.lifecycleActions
            )
            .gridInputHandling(
                actions: pipeline.inputActions
            )
            .contentKeyboardShortcuts(
                config: pipeline.inputActions.keyboardShortcutsConfig
            )
            .batchActionDialogs(
                configuration: pipeline.dialogConfiguration
            )
            .applySettingsChrome(tintColor: configuration.accentColor.color)
            .exposeUndoManager(configuration.undoManager)
            .mainWindowPresentation(pipeline.presentationConfiguration)
            .mainWindowDataSync(pipeline.dataSyncConfiguration)
    }
}
