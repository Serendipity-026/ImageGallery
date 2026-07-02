//
//  ContentView+ContentBody.swift
//  ImageGallery
//
//  V6.123.2: 抽 contentBodyModifiers 主入口 + 3 启动 helper 到独立 file
//    2 段合 1 file (跟 V6.121.2 +Core 范式平行):
//      - contentBodyModifiers: V5.59-2 起点 (40+ 参数 modifier 解 type-check 超时),
//        V6.130 改 BodyActions struct 收口 30 callback
//      - 3 private static helper (onAppearTask / uitestAutoImportIfNeeded / warmupRecentThumbnails):
//        V6.128 抽出, V6.95.53.11 重构 XCUITest auto-import
//    跟 V6.123.1 (+LifecycleHooks) 同范式 — 跨 file extension, 0 access control 调整
//    0 业务改动 — 全部 func 跨 file 可见
//
//  关联字段 (主 file + extension):
//    - ContentViewModel / GridViewModel (Models/ViewModel)
//    - Bindable<ContentViewModel> / Bindable<GridViewModel> (SwiftUI 5.10+)
//    - Photo / Folder / Tag / SmartFolder / ImportProgress (Models)
//    - BodyActions struct (ContentView+BodyActions.swift)
//    - Copy (i18n)
//    - FileManager / ModelContext (SwiftData)
//    - ImageLoader.warmupThumbnails (Utility)
//

import Foundation
import SwiftUI
import SwiftData
import os  // V6.95.53 (V-8 P1): Logger.app for AppleScript 通知 log


// V6.128: 3 private static helper (onAppearTask / uitestAutoImportIfNeeded / warmupRecentThumbnails)
//   之前在 ContentView+Lifecycle.swift 的 extension View (跟 shareSheet / markupSheet 同块, L428-568)
//   抽出来跟 contentBodyModifiers 同 file — 单一职责 (body modifier 生态)
//   保留 `extension View { }` 包, 跟抽出前访问性一致
//   private static 在 extension View 内 = View conformance 上的 private static (Self. 调用)
extension View {
    private static func onAppearTask(
        model: ContentViewModel,
        modelContext: ModelContext,
        allPhotos: [Photo],
        folders: [Folder],
        allTags: [Tag]
    ) async {
        // V6.28: modelContext 推 model (SwiftData ModelContainer 入口)
        model.modelContext = modelContext
        // V6.28: @Query cache 推 model.grid
        model.grid.allPhotos = allPhotos
        model.grid.folders = folders
        model.grid.allTags = allTags
        // V6.22.0 (P2 #12): Thumbnail warmup — 启动后批量预热最近 50 张
        //   用户进入 grid 时立即看到缩略图 (而不是等懒加载)
        //   .background priority 不抢主线程 + 滚动性能
        //   ModelContainer.fetch 拉最近 50 张 (按 importedAt 降序)
        //   失败 URL (data 损坏 / 文件删) ImageLoader.warmupThumbnails 内部跳过
        await warmupRecentThumbnails(context: modelContext, count: 50)
        // V6.22.11 (XCUITest): launch arg auto-trigger — single launch 测试 fix
        //   之前 V6.22.10: -uitest-import-dir 只在 startImport() 入口检查, 测试需 tap import 按钮
        //   现在: ContentView .task 自动 trigger (onAppear 后 1 次), 测试 launch 后自动 import
        //   prod 完全 noop (无 launch arg 时直接 return)
        await uitestAutoImportIfNeeded(model: model)
    }

    /// V6.95.53.11 (P5+1 hotfix #11): XCUITest auto-import 拆 helper 修 type-check timeout
    ///   之前 inline 在 .task 闭包, 跟 warmupRecentThumbnails 一起让 .task 闭包 25+ statements
    ///   拆 1 步独立: launch arg 解析 + 目录扫描 + importPhotos
    @MainActor
    private static func uitestAutoImportIfNeeded(model: ContentViewModel) async {
        let args = ProcessInfo.processInfo.arguments
        guard let idx = args.firstIndex(of: "-uitest-import-dir"),
              idx + 1 < args.count else { return }
        let dir = args[idx + 1]
        let dirURL = URL(fileURLWithPath: dir)
        let imageExts: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "tiff", "tif", "bmp", "gif", "webp"]
        guard let contents = try? FileManager.default.contentsOfDirectory(at: dirURL, includingPropertiesForKeys: nil) else { return }
        let urls = contents.filter { imageExts.contains($0.pathExtension.lowercased()) }
        guard !urls.isEmpty else { return }
        // V6.22.11: 直接调 importPhotos 跳过 duplicate check dialog (测试不要 dialog)
        //   runImportWithDuplicateCheck 走 async checkDuplicatesAsync 会弹 dialog 阻塞测试
        // V6.95.0: importPhotos 改 async, Task 包一层
        model.importVM.importProgress = ImportProgress(current: 0, total: 0, isImporting: true)
        Task { @MainActor in
            await model.importVM.importPhotos(urls: urls)
        }
    }

    /// V6.22.0 (P2 #12): 拉最近 N 张 photo URLs, 触发 ImageLoader.warmupThumbnails 预热
    ///   - .background priority 不抢主线程 (用户感知启动快)
    ///   - ModelContext.fetch @MainActor (SwiftData @Query 类比)
    ///   - count 50: warmup 大概 1-2s, 用户进入 grid 立即看到缩略图
    ///   - 失败 / 无 photo: URL 数组空, warmup 内部 0 task 启动, 安全 noop
    @MainActor
    private static func warmupRecentThumbnails(context: ModelContext?, count: Int) async {
        guard let context else { return }
        let descriptor = FetchDescriptor<Photo>(
            sortBy: [SortDescriptor(\Photo.importedAt, order: .reverse)]
        )
        // V6.22.0: fetch 限 count — 大库 (5k+) 只 fetch 50, 避免 startup latency spike
        var fetch = descriptor
        fetch.fetchLimit = count
        let photos = (try? context.fetch(fetch)) ?? []
        let urls = photos.map { $0.fileURL }
        guard !urls.isEmpty else { return }
        // .background: 最低 priority, 让主线程滚动/响应优先
        await Task(priority: .background) {
            await ImageLoader.warmupThumbnails(urls: urls, maxPixelSize: 200)
        }.value
    }

    /// V6.95.53.11 (P5+1 hotfix #11): 复原 uitestAutoImportIfNeeded — hotfix #11 拆 helper 修 type-check timeout
    ///   V6.62 (P4.8) 删过 1 次, V6.95.53.11 重新加回 (新位置, 新签名)
}
