import SwiftUI

extension View {
    @MainActor
    func mainWindowPresentation(_ configuration: MainWindowPresentationConfiguration) -> some View {
        self
            .exposeMainWindowActions(.make(from: configuration.focusedActionsConfiguration))
            .mainWindowSheets(.make(from: configuration))
            .fatalErrorAlert(model: configuration.model)
    }
}
