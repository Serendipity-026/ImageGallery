import SwiftData
import SwiftUI

struct MainWindowDataSyncConfiguration {
    let model: ContentViewModel
    let modelContext: ModelContext
    let allPhotos: [Photo]
    let folders: [Folder]
    let allTags: [Tag]
    let smartFolders: [SmartFolder]
    let filterState: FilterState
    let selection: SelectionState
    let onSelectionEscape: () -> Void
}

extension View {
    func mainWindowDataSync(_ configuration: MainWindowDataSyncConfiguration) -> some View {
        self
            .onAppear {
                Self.syncGridCache(
                    model: configuration.model,
                    allPhotos: configuration.allPhotos,
                    folders: configuration.folders,
                    allTags: configuration.allTags,
                    smartFolders: configuration.smartFolders
                )
            }
            .contentStartupTask(
                model: configuration.model,
                modelContext: configuration.modelContext
            )
            .notificationHandlers(
                model: configuration.model,
                filterState: configuration.filterState,
                selection: configuration.selection,
                onSelectionEscape: configuration.onSelectionEscape
            )
            .modelStateSync(
                model: configuration.model,
                allPhotos: configuration.allPhotos,
                folders: configuration.folders,
                allTags: configuration.allTags,
                smartFolders: configuration.smartFolders
            )
    }
}

private extension View {
    func contentStartupTask(
        model: ContentViewModel,
        modelContext: ModelContext
    ) -> some View {
        self.task {
            await Self.onAppearTask(
                model: model,
                modelContext: modelContext
            )
        }
    }
}
