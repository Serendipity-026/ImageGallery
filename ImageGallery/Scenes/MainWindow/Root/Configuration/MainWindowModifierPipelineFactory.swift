import SwiftUI

enum MainWindowModifierPipelineFactory {
    @MainActor
    static func make(
        from configuration: MainWindowModifierConfiguration
    ) -> MainWindowModifierPipelineConfiguration {
        MainWindowModifierPipelineConfiguration(
            lifecycleActions: .make(from: configuration),
            inputActions: .make(from: configuration),
            dialogConfiguration: .make(from: configuration),
            presentationConfiguration: .make(from: configuration),
            dataSyncConfiguration: .make(from: configuration)
        )
    }
}
