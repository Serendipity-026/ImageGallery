import SwiftData
import SwiftUI

struct MainWindowModifierConfiguration {
    // MARK: - Core

    let model: ContentViewModel
    let bindableGrid: Bindable<GridViewModel>
    let settings: UserSettings
    let modelContext: ModelContext

    // MARK: - Data

    let data: MainWindowModifierData

    // MARK: - State

    let state: MainWindowModifierState

    // MARK: - Presentation

    let presentation: MainWindowModifierPresentation

    // MARK: - Actions

    let actions: MainWindowBodyActions
}
