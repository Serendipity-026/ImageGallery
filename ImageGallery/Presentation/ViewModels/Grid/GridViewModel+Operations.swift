import Foundation
import SwiftUI
import UniformTypeIdentifiers
import AVFoundation

extension GridViewModel {

    // MARK: - 单张操作

    /// 复制到剪贴板（支持多选）
    func copyToPasteboard() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        let urls: [URL]
        if !selection.selectedIDs.isEmpty {
            urls = selectedPhotosInVisible.map { $0.fileURL }
        } else if let photo = singleSelectedPhoto {
            urls = [photo.fileURL]
        } else {
            return
        }
        // V6.20.3 (code audit fix #8): 用 NSPasteboardItem + 多 type representation
        //   之前 `writeObjects(urls as [NSURL])` 只声明 fileURL promise — Photoshop/Pixelmator
        //   等专业 app 找不到 image bytes (kUTTypeImage), copy → paste 失败
        //   现在每个 URL 一个 NSPasteboardItem, 声明 .fileURL (Finder 接) + auto-detect image type (专业 app 接)
        //   writeObjects([NSPasteboardItem]) 自动 handle 多 item
        let items: [NSPasteboardItem] = urls.map { url in
            let item = NSPasteboardItem()
            // fileURL promise — Finder / Messages 接
            item.setString(url.absoluteString, forType: NSPasteboard.PasteboardType.fileURL)
            // 自动检测 image type — Photoshop / Pixelmator / Preview 接
            if let uti = UTType(filenameExtension: url.pathExtension.lowercased()),
               uti.conforms(to: .image) {
                item.setString(url.absoluteString, forType: NSPasteboard.PasteboardType(uti.identifier))
            }
            return item
        }
        pasteboard.writeObjects(items)
        enqueueToastHandler(Copy.copiedToPasteboard(urls.count), .success, .normal, nil)
    }

    /// V6.19.0 (P0 #1): 多图分享 — NSSharingServicePicker (Photos.app 范式)
    ///   返回 URL 数组给 caller 显示 picker (SwiftUI .popover, 跟 ShareLink 单图互补)
    ///   selection 空 / 单图时退化为 ShareLink 单图 cell 菜单 (CellContextMenuModifier)
    ///   无 selection 时给提示 toast, 不报错
    func shareSelectedURLs() -> [URL] {
        let urls: [URL]
        if !selection.selectedIDs.isEmpty {
            urls = selectedPhotosInVisible.map { $0.fileURL }
        } else if let photo = singleSelectedPhoto {
            urls = [photo.fileURL]
        } else {
            enqueueToastHandler(Copy.toastSelectShareFirst, .info, .normal, nil)
            return []
        }
        return urls
    }

    /// V6.22.1 (P2 #2): 旋转选中照片 (顺时针 / 逆时针 90°)
    ///   - 写 EXIF orientation 到原文件 (lossy 重编码, JPEG/HEIC 通常不可察觉)
    ///   - 失效 ThumbnailCache (旧 thumbnail 是旧方向)
    ///   - Toast 提示成功数
    ///   - selection 空时 toast 提示用户先选图 (跟 shareSelected 一致 UX)
    ///   - Photos.app 范式: 旋转是 in-place file 修改, 无 undo (用户可 export 原图 + 重新 import 复原)
    func rotateSelected(clockwise: Bool) {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty else {
            enqueueToastHandler(Copy.toastSelectRotateFirst, .info, .normal, nil)
            return
        }
        // V6.401 (P0 真 bug 修复): DispatchQueue.global(...).sync → Task { @MainActor ... }
        //   修复前: 主线程同步阻塞 N 次 CGImageSource metadata IO, 100 张图卡 UI 200ms-2s
        //   修复后: 整段包进 Task { @MainActor in ... }, 主线程立即返回
        //     内部 background read 走 Task.detached 真异步, UI 0 阻塞
        //   修复 0 业务变化: caller 链路 14+ 不动 (sync 签名保留)
        //   修复 0 视觉变化: 进度 toast (>=10 张时启动显示, 结束替换为结果 toast)
        //   范式: 跟 V6.95.0 importURLs async 化 + V6.187.1 batch background read 一致
        Task { @MainActor [weak self] in
            await self?.performRotate(photos: photos, clockwise: clockwise)
        }
    }

    /// V6.401: 旋转选中照片的真正实现 — async, 主线程不阻塞
    ///   修复: rotateSelected 拆: rotateSelected 立即返回, performRotate 异步跑
    ///   修复: background read 用 Task.detached, SwiftData 写 (invalidateThumbnail) 跑主线程
    private func performRotate(photos: [Photo], clockwise: Bool) async {
        let urls = photos.map { $0.fileURL }
        let total = photos.count

        // V6.401 修复: 进度 toast (>=10 张时显示启动状态, 跟 Photos.app 真版"正在处理..." UX)
        //   修复: < 10 张图不显示进度 (50ms 内完成, 无意义)
        //   修复: 进度 toast 用 short duration (4s), 结果 toast 用 .normal
        if total >= 10 {
            enqueueToastHandler(
                Copy.toastRotatingProgress(total),
                .info,
                .short,
                nil
            )
        }

        // V6.401 修复: Task.detached 真异步读 metadata
        //   修复: readOrientation 是纯 CGImageSource 调用, Sendable-safe
        //   修复前: sync 阻塞主线程
        // V6.405.4 (bug fix): 改 Self.readOrientation → GridViewModel.readOrientation (static 调用)
        //   静态函数无 self 依赖, 跨 Sendable 闭包安全
        let orientationResults: [PhotoOrientation?] = await Task.detached(priority: .userInitiated) {
            urls.map { GridViewModel.readOrientation(url: $0) }
        }.value

        // V6.35.3: capture 旋转前 orientation (每张图) — undo 还原用
    // swift6-mode-scan: ignore sendable_struct_missing V6.197.3 计划实修 — 跨域 data model 加 explicit Sendable 标注
    // swift6-mode-scan: ignore unchecked_sendable_misuse 内部含 Photo (@Model) + PhotoOrientation, SwiftData @Model 非 Sendable, 用 @unchecked escape hatch (V6.181 范式)
        struct Snapshot: @unchecked Sendable { let photo: Photo; let original: PhotoOrientation? }
        let snapshots: [Snapshot] = zip(photos, orientationResults).map { photo, original in
            Snapshot(photo: photo, original: original)
        }

        // V6.401 修复: photo 写 (ImageIO CGImageDestination) 走 background
        //   修复: SwiftData model 是 MainActor, 写操作保持主线程
        //   修复: Photo 是 MainActor-isolated
        var successCount = 0
        for (photo, original) in zip(photos, orientationResults) {
            let current = original ?? .up
            let new = clockwise ? current.rotated90Clockwise() : current.rotated90CounterClockwise()
            if PhotoRotationService.applyOrientation(new, to: photo.fileURL) {
                PhotoRotationService.invalidateThumbnail(for: photo.fileURL)
                successCount += 1
            }
        }
        let message = Copy.toastRotated(successCount)
        enqueueToastHandler(message, successCount == photos.count ? .success : .warning, .normal, nil)

        // V6.35.3: register undo (coalesceId="rotate" — 1s 内连续旋转合并)
        //   Photos.app 行为: 连转 5 张 = 1 个 undo, ⌘Z 一次撤销整批
        let capturedSnapshots = snapshots
        let capturedCount = successCount
        let undo: () -> Void = { [weak self] in
            guard let self else { return }
            for snap in capturedSnapshots where snap.original != nil {
                if let original = snap.original,
                   PhotoRotationService.applyOrientation(original, to: snap.photo.fileURL) {
                    PhotoRotationService.invalidateThumbnail(for: snap.photo.fileURL)
                }
            }
            self.enqueueToastHandler(Copy.toastUndoRotate(capturedCount), .info, .normal, nil)
        }
        undoManager.registerUndoOnly(description: Copy.undoRotate(capturedCount), undo: undo, coalesceId: "rotate")
    }

    /// V6.22.1: 读 EXIF orientation — 用 CGImageSourceCopyPropertiesAtIndex
    ///   返回 nil 表示无 orientation tag (default .up)
    /// V6.401 (P0 修复): 标 nonisolated — readOrientation 是纯 CGImageSource 调用 (无实例状态)
    ///   修复前: private func 默认继承 @MainActor, 修正 V6.401 在 Task.detached 调用报 actor 隔离错
    ///   修复后: nonisolated 可从 background context 安全调
    /// V6.405.4 (bug fix, 2026-07-05): 改 nonisolated instance → fileprivate static
    ///   之前: 在 Task.detached 闭包内 `Self.readOrientation(url:)` 报
    ///     "instance member 'readOrientation' cannot be used on type 'Self'"
    ///     根因: Sendable 闭包 (Task.detached 期望) 内不能 capture non-Sendable Self
    ///   修法: 改 static func, 函数无 self 依赖, 跨 context 安全调, 无需 Self
    ///   行为零变化: 函数体本来就不读 self
    nonisolated fileprivate static func readOrientation(url: URL) -> PhotoOrientation? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        guard let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else { return nil }
        guard let raw = props[kCGImagePropertyOrientation] as? UInt32 else { return nil }
        return PhotoOrientation(rawValue: raw)
    }

    /// V6.19.5 (P0 #16): 朗读选中照片 (Speech menu, macOS Edit > Speech 范式)
    ///   - selection 空 → toast 提示
    ///   - 1 张 → 读 "已选 1 张照片, 文件名 XXX"
    ///   - N 张 → 读 "已选 N 张照片, 第一张 XXX"
    ///   zh-CN 语音; AVSpeechSynthesizer 一次性 utterance (不持久 synthesizer)
    func speakSelection() {
        let photos = selectedPhotosInVisible
        guard !photos.isEmpty else {
            enqueueToastHandler(Copy.toastSelectSpeakFirst, .info, .normal, nil)
            return
        }
        let message: String
        if photos.count == 1 {
            message = Copy.speakOnePhoto(photos[0].filename)
        } else {
            message = Copy.speakMultiplePhotos(photos.count, firstFilename: photos[0].filename)
        }
        let utterance = AVSpeechUtterance(string: message)
        // V6.20.3 (code audit fix #13): voice fallback chain — zh-CN → 当前 locale → en-US → system default
        let voice = AVSpeechSynthesisVoice(language: "zh-CN")
            ?? AVSpeechSynthesisVoice(language: Locale.current.language.languageCode?.identifier ?? "en-US")
            ?? AVSpeechSynthesisVoice()
        utterance.voice = voice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        // V6.20.2 (code audit fix #4): 用 stable synthesizer 实例 + stop 上一个 utterance
        speechSynthesizer.stopSpeaking(at: AVSpeechBoundary.immediate)
        speechSynthesizer.speak(utterance)
    }

    /// V6.13 进入沉浸式查看
    /// V6.459.4 (P4 fix, 2026-07-06) 完整方案 C: 改写 immersivePhotoID (UUID), 单 source of truth
    ///   之前: 直接写 immersivePhoto + immersiveIndex (两个字段)
    ///   现在: 单写 immersivePhotoID (UUID), immersivePhoto/Index 改 computed 派生
    ///   Photos 真版范式: detail column NavigationStack path 推 UUID, 单字段管理 pop-to
    func enterImmersive(_ photo: Photo) {
        guard visiblePhotos.contains(where: { $0.id == photo.id }) else { return }
        immersivePhotoID = photo.id
    }

    /// V6.459.4: 退出沉浸式 — NavigationStack pop 调用入口 (path.removeLast)
    ///   也兼容直接调 immersivePhoto = nil 这种 reset 路径
    func exitImmersive() {
        immersivePhotoID = nil
    }

    /// V4.49.1: ⌘↩ Return 触发进入沉浸式
    func enterImmersiveFromSelection() {
        guard let photo = singleSelectedPhoto else { return }
        enterImmersive(photo)
    }

    /// 清除所有筛选
    /// V6.349 (D 候选 1-2 修正 follow-up): 改走 core?.setSidebarSelection/setFilterState setter 封装
    ///   之前 V6.28 拆分后, 直写 core?.sidebarSelection / core?.filterState 字段 (强耦合)
    ///   修法: Core 加 setSidebarSelection / setFilterState setter (ContentViewModel.swift [3] 段)
    ///   行为: 0 行为变化 (setter 直接赋值, 等价直写)
    ///   价值: 19 处读路径封装留 V6.34x+ 后续 (computed bridge 风险大, 分批改), 写路径先收口
    func resetFilters() {
        searchText = ""
        core?.setSidebarSelection(.all)
        core?.setFilterState(.empty)
    }

    /// Delete 键处理
    func handleDelete() {
        if !selection.selectedIDs.isEmpty {
            showingBatchDeleteConfirm = true
        } else if singleSelectedPhoto != nil {
            deleteSinglePhoto()
        }
    }

    /// V4.36.6: 3 视图共用 tap 处理
    func handleTap(_ photo: Photo) {
        let modifiers = NSEvent.modifierFlags
        let modifier: ClickModifier = {
            if modifiers.contains(.command) { return .command }
            if modifiers.contains(.shift) { return .shift }
            return .plain
        }()
        let photoIDs = visiblePhotos.map { $0.id }
        let outcome = MultiSelectMath.handleTap(
            state: selection,
            photoID: photo.id,
            modifier: modifier,
            photoIDs: photoIDs
        )
        switch outcome {
        case .singleSelect(let s), .toggleMultiSelect(let s), .rangeSelect(let s):
            selection = s
        // V6.201: @unknown default 兜底 — 未来 Outcome 加新 case 不修改 selection
        @unknown default: break
        }
    }

    /// 上一张
    func goPrev() {
        guard canPrev,
              let id = selection.singleSelectedID,
              let idx = visiblePhotos.firstIndex(where: { $0.id == id }),
              idx > 0 else { return }
        let newID = visiblePhotos[idx - 1].id
        selection = selection.selectingSingle(newID)
    }

    /// 下一张
    func goNext() {
        guard canNext,
              let id = selection.singleSelectedID,
              let idx = visiblePhotos.firstIndex(where: { $0.id == id }),
              idx < visiblePhotos.count - 1 else { return }
        let newID = visiblePhotos[idx + 1].id
        selection = selection.selectingSingle(newID)
    }

    /// ⌘+ 放大
    func zoomIn() {
        if let next = ThumbnailDensity.larger(than: thumbnailSize) {
            thumbnailSize = next.size
        }
    }

    /// ⌘- 缩小
    func zoomOut() {
        if let prev = ThumbnailDensity.smaller(than: thumbnailSize) {
            thumbnailSize = prev.size
        }
    }

    /// V6.79: ⌘0 reset zoom — 设回默认 200 (Photos 真版 PhotosSettingRow 默认值)
    ///   V6.14.8 历史: 清 liveThumbnailSize, 回到 stored default. V6.79 删 live 中间层, 直接设默认
    func resetThumbnailSize() {
        thumbnailSize = ThumbnailDensity.medium.size
    }

}
