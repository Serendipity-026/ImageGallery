//
//  SidebarView+DropHandlers.swift
//  ImageGallery
//
//  Sidebar Drop handlers (photo → folder / photo → trash / drop highlight)
//  V6.96.38.1: 从 SidebarView.swift 抽出 — 1 抽 182 行
//    - handlePhotoDrop / performMove — 拖到 folder 行的处理器
//    - handleTrashDrop / performTrash — 拖到 trash 行的处理器
//    - folderDropHighlight — drop target 高亮背景 (跟 rows 强耦合)
//  - @State dropTargetFolderID 留主 file (property wrapper 不能 extension 内 declare)
//
//  V3.6.33: 从 [NSItemProvider] + public.text UUID 改为 [URL] + fileURL 查找
//   .dropDestination(for: URL.self) 直接给 [URL] (已 deserialized)
//  V3.5.18: 捕获持久化 ID + context, SwiftData @Model 对象在主线程上操作
//  V3.5.20 修复崩溃: performMove 不再走 ImageGalleryUndoManager.registerAction
//  V3.6.52: 从 photoSelection 派生 selectedIDs 快照 (drag 期间防逸出)
//  V3.5.17: drop highlight fill + border, Photos.app 风格
//  V3.6.36: 改用 springGentle 替换 quick + 0.20 → 0.28 透明度 + 加 shadow "抬起"感
//  V6.10: 拖入 Finder 外部文件 (在 allPhotos 里查不到) → false 让 SwiftUI 走 no-drop 光标
//  V6.10: trashed 数量 0 时返 false (不消费 drop), 视觉/光标反馈错修
//  V6.11: 一次 fetch 替 N+1, 跟 ContentViewModel.batchMove 模式一致
//  V6.14.9: 砍 undoManager.registerAction, undo 走回收站恢复
//  V6.62: try? → do/catch + toast 错误 (P3.1 move / P3.2 trash)
//  V6.66: drop target 阴影改 Elevation.standard token
//  V6.95.0: 修错用 toastBatchMoveFetchFailed (trash fetch 失败用移动文案) → 用 toastTrashFetchFailed
//

import SwiftUI
import SwiftData  // V6.214: PersistentIdentifier + ModelContext 类型需要 SwiftData import

extension SidebarView {
    func handlePhotoDrop(urls: [URL], to folder: Folder) -> Bool {
        // V3.6.33: 从 [NSItemProvider] + public.text UUID 改为 [URL] + fileURL 查找
        //   .dropDestination(for: URL.self) 直接给 [URL]（已 deserialized）
        //   按 fileURL 在 allPhotos 找 Photo 对象（fileURL 是 SwiftData @Model 字段，unique）
        //   比旧版本少一层 NSItemProvider + 异步 loadDataRepresentation
        //
        // V3.5.18 修复 crash 模式仍然适用：捕获持久化 ID（folderID）+ context，
        // SwiftData @Model 对象在主线程上操作。

        // 主线程上捕获所有需要的状态
        let folderID = folder.persistentModelID
        let capturedContext = modelContext
        let capturedAllPhotos = model.grid.allPhotos  // 查 photo 用的快照 (V6.28 cache 范式)
        // V3.6.52: 从 photoSelection 派生 selectedIDs 快照（drag 期间防逸出）
        let capturedSelectedIDs = photoSelection.selectedIDs

        // 找到拖动的 photo（按 fileURL 匹配）
        // 多选时：拖动的是单张（.draggable 是 per-view），但如果用户在多选状态拖了被选中的那张，
        // 我们把整个 selectedIDs 一起移动到 folder
        let draggedFileURLs = Set(urls)
        let draggedPhotos = capturedAllPhotos.filter { draggedFileURLs.contains($0.fileURL) }
        guard !draggedPhotos.isEmpty else { return false }

        performMove(
            draggedPhotos: draggedPhotos,
            folderID: folderID,
            folderName: folder.name,
            selectedIDs: capturedSelectedIDs,
            context: capturedContext
        )
        return true
    }

    /// 实际执行移动（主线程，已验证所有对象有效）
    func performMove(
        draggedPhotos: [Photo],
        folderID: PersistentIdentifier,
        folderName: String,
        selectedIDs: Set<UUID>,
        context: ModelContext
    ) {
        // V3.5.20 修复崩溃：performMove 不再走 ImageGalleryUndoManager.registerAction
        // V3.6.33: 多选时整组移动：拖动的是被选中的图，就移动整个 selectedIDs
        // V6.10: undo 恢复——undoManager 从 ContentView 注入 (init let)
        //   跟 ContentViewModel.batchMove (L803) 模式一致:
        //   action 闭包做实际 move + save, undo 闭包回滚 folder + save

        // 重新获取 folder（如果原对象已删除，这里会返回 nil）
        guard let folder = context.model(for: folderID) as? Folder else { return }

        // 多选判断：被拖的任一 photo 在 selectedIDs 中 → 移动整组
        let draggedIDs = Set(draggedPhotos.map { $0.id })
        let idsToMove: Set<UUID>
        if !selectedIDs.isEmpty && !draggedIDs.intersection(selectedIDs).isEmpty {
            idsToMove = selectedIDs
        } else {
            idsToMove = draggedIDs
        }

        // 拉取要移动的 photos（V6.11: 一次 fetch 替 N+1——N 张图 = N 次 SQLite round-trip
        //   之前 for id in idsToMove { FetchDescriptor; fetch; first } 每次拖 100 张 = 100 次
        //   改 #Predicate { idsToMove.contains($0.id) } 一次拿所有, 跟 ContentViewModel.batchMove 模式一致
        // V6.62 (P3.1): try? → do/catch + toast 错误 — 之前静默 fail-open (drag drop 完全无反馈)
        let photos: [Photo]
        do {
            photos = try context.fetch(FetchDescriptor<Photo>(predicate: #Predicate { idsToMove.contains($0.id) }))
        } catch {
            // V6.62: fetch 失败 (DB corruption / schema mismatch) toast 提示 — 之前静默无响应
            model.enqueueToast(
                Copy.toastBatchMoveFetchFailed(error.localizedDescription),
                type: .error
            )
            return
        }
        guard !photos.isEmpty else { return }

        // V6.14.9: 砍 `undoManager.registerAction` — 跟 ContentViewModel.batchMove (V6.14.4) 同根
        //   根因: registerAction → Foundation.UndoManager.registerUndo(withTarget:) 把
        //   ImageGalleryUndoManager 强引用, 加 action 闭包强捕获 self → 强引用环
        //   在 Swift Testing @MainActor + ModelContainer + run loop 组合下死锁
        //   SidebarView.performMove 之前没人 follow up batchMove 的修法
        //   现在统一砍 — undo 走回收站恢复 (跟 batchMove 同处理)
        //   后续 V6.14.10 重做 ImageGalleryUndoManager (自写 stack) 再恢复
        for photo in photos {
            photo.folder = folder
        }
        // V6.386 (P2 #2 修真根因 #7 修真根因): SidebarView performMove save 修真根因
        //   修真根因前: photo.folder = folder + context.saveWithLog() 静默, save 失败 0 toast
        //     修真根因 path: 修真根因 修真根因 修真根因 修真根因 修真根因 修真根因 修真根因 修真根因 修真根因, 修真根因 修真根因 修真根因 修真根因 修真根因 修真根因 修真根因
        //   修真根因后: saveWithLog(onError:) 发 .photoFolderMoveFailed NotificationCenter
        //     ContentView 修真根因 (V6.376 + V6.378 修真根因 修真根因 修真根因) → present(GalleryError.photoFolderMoveFailed) toast
        //   范式: 跟 V6.378 CellContextMenuModifier 修真根因 1:1 (复用 V6.378 基础设施)
        //     修真根因 NotificationCenter 信号, 0 4 层 closure plumbing
        //   folderName: folder.name (跟 description 修真根因 修真根因)
        //   修真根因 0 业务变化: performMove 业务 0 变化 (folder 修真根因 修真根因)
        context.saveWithLog { error in
            NotificationCenter.default.post(
                name: .photoFolderMoveFailed,
                object: PhotoFolderMoveError(operation: .assign, folderName: folder.name, underlying: error)
            )
        }
    }

    // V3.6.12 + V3.6.33: 拖到 trash 行的处理器
    func handleTrashDrop(urls: [URL]) -> Bool {
        // 主线程上捕获状态
        let capturedContext = modelContext
        let capturedAllPhotos = model.grid.allPhotos  // V6.28 cache 范式
        // V3.6.52: 从 photoSelection 派生 selectedIDs 快照（drag 期间防逸出）
        let capturedSelectedIDs = photoSelection.selectedIDs

        let draggedFileURLs = Set(urls)
        let draggedPhotos = capturedAllPhotos.filter { draggedFileURLs.contains($0.fileURL) }
        // V6.10: 拖入 Finder 外部文件 (在 allPhotos 里查不到) → false 让 SwiftUI 走 no-drop 光标
        guard !draggedPhotos.isEmpty else { return false }

        // V6.10: 拿 trashed 数量, 0 时返 false (不消费 drop). 之前 return true 无条件,
        //   即便 photo 全部已在 trash 没真删也消费, 视觉/光标反馈错
        let trashedCount = performTrash(
            draggedPhotos: draggedPhotos,
            selectedIDs: capturedSelectedIDs,
            context: capturedContext
        )
        return trashedCount > 0
    }

    /// 实际执行 recycle（trash drop 用）
    /// - Returns: 实际 trash 的照片数 (过滤已在 trash / 找不到的)
    func performTrash(
        draggedPhotos: [Photo],
        selectedIDs: Set<UUID>,
        context: ModelContext
    ) -> Int {
        // 多选时整组 trash：拖动的是被选中的图，就 trash 整组
        let draggedIDs = Set(draggedPhotos.map { $0.id })
        let idsToTrash: Set<UUID>
        if !selectedIDs.isEmpty && !draggedIDs.intersection(selectedIDs).isEmpty {
            idsToTrash = selectedIDs
        } else {
            idsToTrash = draggedIDs
        }

        // 拉取 photos（V6.11: 一次 fetch 替 N+1, 跟 performMove 同模式）
        //   之前 N 张 trash = N 次 fetch, 改 #Predicate { idsToTrash.contains($0.id) } 一次
        // V6.62 (P3.2): try? → do/catch + toast 错误 — 跟 performMove 同模式
        let allPhotos: [Photo]
        do {
            allPhotos = try context.fetch(FetchDescriptor<Photo>(predicate: #Predicate { idsToTrash.contains($0.id) }))
        } catch {
            // V6.95.0: 之前错用 toastBatchMoveFetchFailed (拖到废纸篓的 fetch 失败用移动文案, 用户看不懂)
            model.enqueueToast(
                Copy.toastTrashFetchFailed(error.localizedDescription),
                type: .error
            )
            return 0
        }
        // V6.11: 过滤掉已在 trash 的——保留原 isInTrash 过滤
        let photos = allPhotos.filter { !$0.isInTrash }
        guard !photos.isEmpty else { return 0 }

        // recycle（软删）
        let service = RecycleBinService(storage: .shared, modelContext: context)
        for photo in photos { service.recycle(photo) }
        return photos.count
    }

    // 拖拽高亮背景（V3.5.17：fill + border，Photos.app 风格）
    // V3.6.36: 改用 springGentle 替换 quick（0.15s 太快，视觉像突现）
    //   + 0.20 → 0.28 透明度（更明显）+ 加 .shadow 让高亮有"抬起"感
    @ViewBuilder
    func folderDropHighlight(_ folder: Folder) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: Radius.sm)
                .fill(dropTargetFolderID == folder.id
                      ? Surface.dropTarget(for: colorScheme)
                      : Color.clear)
                .padding(-4)
            RoundedRectangle(cornerRadius: Radius.sm)
                .stroke(dropTargetFolderID == folder.id
                        ? Color.accentColor
                        : Color.clear,
                        lineWidth: BorderWidth.selected)
                .padding(-4)
                // V6.66 (Wave 2 调用点迁移): drop target 阴影改 Elevation.standard
                //   之前: hardcode radius 6 + opacity 0.4 (accent)
                //   现在: standard.radius 6 + 标准 elevation opacity (但用 accent 颜色强调 drop)
                //   token 提供 radius / y 单一真相源, color 仍走 accent (drop 强提示)
                .shadow(
                    color: dropTargetFolderID == folder.id
                        ? Color.accentColor.opacity(0.4)
                        : .clear,
                    radius: Elevation.standard.radius,
                    y: Elevation.standard.y
                )
        }
        .animation(Animations.springGentle, value: dropTargetFolderID == folder.id)
    }
}
