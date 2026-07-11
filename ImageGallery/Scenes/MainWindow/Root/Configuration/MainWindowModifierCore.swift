import SwiftData
import SwiftUI

struct MainWindowModifierCore {
    let model: ContentViewModel
    let bindableGrid: Bindable<GridViewModel>
    let settings: UserSettings
    let modelContext: ModelContext
}

extension MainWindowModifierCore {
    @MainActor
    static func make(from contentView: ContentView) -> Self {
        Self(
            model: contentView.model,
            bindableGrid: contentView.bindableGrid,
            settings: contentView.settings,
            modelContext: contentView.modelContext
        )
    }
}
