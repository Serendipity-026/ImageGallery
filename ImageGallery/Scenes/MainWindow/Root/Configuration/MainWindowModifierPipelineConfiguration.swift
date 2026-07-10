import SwiftUI

struct MainWindowModifierPipelineConfiguration {
    let lifecycleActions: MainWindowLifecycleActions
    let inputActions: MainWindowInputActions
    let dialogConfiguration: MainWindowDialogConfiguration
    let presentationConfiguration: MainWindowPresentationConfiguration
    let dataSyncConfiguration: MainWindowDataSyncConfiguration
}
