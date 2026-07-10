import SwiftData
import SwiftUI

struct MainWindowPresentationConfiguration {
    let model: ContentViewModel
    let modelContext: ModelContext
    let bindableGrid: Bindable<GridViewModel>
    let folders: [Folder]
    let visiblePhotos: [Photo]
    let selection: SelectionState
    let photoDetailCommands: Binding<PhotoDetailCommandTokens>
    let focusSearch: @MainActor () -> Void
    let actions: MainWindowBodyActions
}

extension View {
    @MainActor
    func mainWindowPresentation(_ configuration: MainWindowPresentationConfiguration) -> some View {
        self
            .exposeMainWindowActions(.make(
                model: configuration.model,
                modelContext: configuration.modelContext,
                folders: configuration.folders,
                visiblePhotos: configuration.visiblePhotos,
                selection: configuration.selection,
                photoDetailCommands: configuration.photoDetailCommands,
                focusSearch: configuration.focusSearch,
                actions: configuration.actions
            ))
            // P4.2: 批量重命名 sheet + 通知监听 (V6.28: showingBatchRenameSheet 在 grid)
            .batchRenameSheet(
                model: configuration.model,
                selection: configuration.selection,
                visiblePhotos: configuration.visiblePhotos,
                showingBatchRename: configuration.bindableGrid.showingBatchRenameSheet
            )
            // P4.1.1: 智能文件夹创建 sheet
            //   ContentView 是 model @Bindable owner (跟 batchRenameSheet 同模式)
            .smartFolderCreateSheet(
                model: configuration.model,
                showingSheet: configuration.bindableGrid.showingNewSmartFolderSheet,
                pendingFilter: configuration.model.grid.pendingSmartFolderFilter ?? .empty
            )
            // V6.19.0 (P0 #1): 分享 sheet — File 菜单 ⌘⇧E 触发 NSSharingServicePicker
            .shareSheet(model: configuration.model)
            // V6.162 (C21 follow-up): fatal error alert 顶层接线
            //   present(_:) .fatal severity 写入 model.fatalErrorBinding → alert 弹
            .fatalErrorAlert(model: configuration.model)
    }
}
