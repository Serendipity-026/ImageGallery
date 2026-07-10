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
            // Sync SwiftData @Query snapshots into model.grid outside body evaluation.
            // These fields are @ObservationIgnored, so grid refresh is signaled explicitly.
            .onAppear {
                Self.syncGridCache(
                    model: configuration.model,
                    allPhotos: configuration.allPhotos,
                    folders: configuration.folders,
                    allTags: configuration.allTags,
                    smartFolders: configuration.smartFolders
                )
            }
            // Swift 6 strict mode: 在 ViewBuilder 里, .task(id:) 易跟 Foundation Task.init 重叠.
            // 走显式 View extension (Self.task), 仅 onAppear 触发 1 次.
            .contentStartupTask(
                model: configuration.model,
                modelContext: configuration.modelContext
            )
            // V6.95.53.21 (hotfix #21): 14 .onReceive + 1 .onChange 拆 notificationHandlers helper,
            //   内部 15 modifier 拆 3 个 Group { } + self. 前缀降 type-check 推断复杂度.
            .notificationHandlers(
                model: configuration.model,
                filterState: configuration.filterState,
                selection: configuration.selection,
                onSelectionEscape: configuration.onSelectionEscape
            )
            // V6.95.53.20 (hotfix #20): 4 個 .onChange 拆 modelStateSync helper.
            //   修: self.modelStateSync(...) 作为 return value, helper 内部已经把 4 个 .onChange 加到 self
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
