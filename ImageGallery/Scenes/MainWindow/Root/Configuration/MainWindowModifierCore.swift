import SwiftData
import SwiftUI

struct MainWindowModifierCore {
    let model: ContentViewModel
    let bindableGrid: Bindable<GridViewModel>
    let settings: UserSettings
    let modelContext: ModelContext
}
