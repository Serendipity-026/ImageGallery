import SwiftUI
import SwiftData
import AppKit

// V6.156 (UI refactor 14/?): 修 V6.115 抽 PhotoGridView+Preview 漏 modelContainer
//   PhotoGridView @Query allPhotos/folders/allTags 需要 SwiftData ModelContext
//   之前 #Preview 没 .modelContainer, Xcode 26.5 报 "missing arguments for parameters
//   'allPhotos', 'folders', 'allTags' in call" (auto-synth init 需要传 3 个 @Query property
//   默认值, 缺 modelContext 注入) + "'PhotoGridView' initializer is inaccessible due
//   to 'private' protection level" (Xcode 26 SDK 把 @Query 注入的 init 收 private)
//   修: Preview 走 in-memory ModelContainer (跟 V6.67 BatchRenameSheet preview 同 pattern)
//   0 业务代码改动, 0 视觉/行为变化
#Preview {
    // V6.67 (Q1 force unwrap cleanup): try! 在 Preview 宏里是 idiomatic Swift 范式
    // access-scan: ignore force_unwrap V6.67 Preview 范式 — #Preview 宏内 try! ModelContainer idiomatic, 失败 Preview 不渲染 (vs app 崩), dev-only 副作用
    let container = try! ModelContainer(
        for: Photo.self, Folder.self, Tag.self, SmartFolder.self,
        configurations: ModelConfiguration(isStoredInMemoryOnly: true)
    )
    PhotoGridView(
        selection: .constant(SelectionState()),
        isMarqueeActive: .constant(false),
        marqueeRect: .constant(nil),
        // V6.95.50 (P0-B): box select cursor point — Preview no-op
        marqueeCursorPoint: .constant(nil),
        folder: nil,
        tag: nil,
        searchText: "",
        filterUnfiled: false,
        filterDuplicates: false,
        filterRecent7Days: false,
        filterLargeFiles: false,
        filterInTrash: false,
        selectedFolderIDs: [],
        selectedTagIDs: [],
        selectedShapes: [],
        filterMinRating: 0,
        retentionDays: 30,
        thumbnailSize: .constant(170),
        layoutMode: .squareFit,  // V6.12.12: .square 砍了, Preview 默认 .squareFit
        sortOption: .importedAtDesc,
        scrollAnchorPhotoID: nil,  // V5.60-6: Preview 不需要 anchor
        onScrollAnchorChange: { _ in },  // V5.61-1: Preview no-op
        onVisiblePhotosChange: { _ in },
        onImport: {},
        onBatchDelete: {},
        onClearMultiSelect: {},
        onDoubleTap: { _ in },
        onClearFilters: {},
        onExportComplete: { _ in },
        onReorder: {},
        // V6.22.1: Preview no-op 旋转
        onRotate: { _, _ in },
        // V6.94.1: Preview no-op 标注
        onMarkup: { }
    )
    .frame(width: SheetMetrics.standardWidth, height: SheetMetrics.standardHeight)
    .modelContainer(container)
}
