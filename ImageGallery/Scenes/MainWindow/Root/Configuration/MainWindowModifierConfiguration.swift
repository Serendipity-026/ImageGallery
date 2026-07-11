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

    let photoDetailCommands: Binding<PhotoDetailCommandTokens>
    let visiblePhotos: [Photo]
    let batchDeleteTitle: String
    let duplicateDialogTitle: String
    let undoManager: ImageGalleryUndoManager
    let accentColor: AccentColor
    let onFocusSearch: @MainActor () -> Void

    // MARK: - Actions

    let actions: MainWindowBodyActions
}
