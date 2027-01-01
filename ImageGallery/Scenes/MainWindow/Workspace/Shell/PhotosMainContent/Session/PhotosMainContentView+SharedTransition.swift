import Foundation
import QuartzCore
import SwiftUI

extension PhotosMainContentView {
    // MARK: - 共享元素转场

    /// 缩略图 → 大图：同一份位图从它在网格里的位置连续放大到查看器的落位。
    ///
    /// 双击打开。起点在切模式**之前**备好，于是查看器挂载的那一帧
    /// 已经处于"让位"状态（`viewerOpacity == 0`），屏幕上直接就是
    /// 那张正在飞的图，不会先闪一帧画好的大图。
    func openPhoto(_ photo: Photo) {
        prewarmDocument(for: photo)
        if let kind = LibraryMediaKind.candidate(for: photo.fileURL),
           kind != .image, kind != .document, kind != .video, kind != .audio {
            onPhotoDoubleTap(photo)
            return
        }
        primeSharedTransition(for: photo)
        onPhotoDoubleTap(photo)
    }

    /// 取起点。拿不到（列表视图、缩略图不在可见区、开了减少动态效果）
    /// 就清空状态，退回原来的一帧切换——不猜一个起点出来。
    func primeSharedTransition(for photo: Photo) {
        sharedTransitionTask?.cancel()
        isExitPrepared = false
        // The native grid also routes Return through openPhoto. Keep the return
        // frame until beginSharedElementTransition consumes it on presentation.
        if !reduceMotion, sharedTransition.isReversing, sharedTransition.source?.photoID == photo.id {
            return
        }
        guard !reduceMotion, readingSession.bookmark(for: photo.fileURL) == nil,
              var source = transitionSource(for: photo.id)
        else {
            sharedTransition.reset()
            resetTransitionAnimation()
            return
        }
        // A document rendition can differ in layout or crop from the image
        // currently visible in the grid. Keep those exact pixels for flight.
        if LibraryMediaKind.candidate(for: photo.fileURL) == .image,
           let preview = ThumbnailCache.shared.sufficientPreview(
            url: photo.fileURL, targetPixelSize: PhotoViewerImageRequest.maxPixelSize
        ) {
            source = PhotoViewerTransitionSource(photoID: source.photoID, image: preview,
                screenRect: source.screenRect, cornerRadius: source.cornerRadius, fillsFrame: source.fillsFrame)
        }
        sharedTransition.begin(source)
        beginTransitionAnimation()
    }

    /// 当前查看器是否正在展示文档。文档的落位是实时视图，没有最终位图，
    /// 正向飞行结束后走"直接揭示"分支。
    var isImmersiveDocument: Bool {
        guard let photo = model.grid.immersivePhoto else { return false }
        return LibraryMediaKind.candidate(for: photo.fileURL) == .document
    }

    /// Markdown 的纸面是打开后才解析、排版的。解析如果等到查看器挂载
    /// 才开始，飞行的这一两秒里页面还是空白，落位时会先看到加载态。
    /// 打开前就把解析排上队，落地时通常已经有内容可画。
    func prewarmDocument(for photo: Photo) {
        guard LibraryMediaKind.candidate(for: photo.fileURL) == .document else { return }
        let ext = photo.fileURL.pathExtension.lowercased()
        guard ext == "md" || ext == "markdown" else { return }
        Task { _ = await MarkdownDocumentStore.shared.document(for: photo.fileURL) }
    }

    /// 两端都拿到才飞行：起点来自网格（可见 cell 的屏幕矩形 + 当前位图），
    /// 终点来自查看器首帧后量出的 Image 矩形。任一端缺失（照片不在可见范围、
    /// 查看器长期没布局出来）就保持原有的一帧切换，绝不留下孤儿图层。
    func beginSharedElementTransition() {
        guard !reduceMotion else { return }
        // Documents do fly: their page rectangle is published by the paper
        // canvas, and the thumbnail carries the flight until the live preview
        // is ready. Video uses its poster and audio uses its cover. Web links
        // keep the plain one-frame switch.
        if let media = model.grid.immersivePhoto,
           let kind = LibraryMediaKind.candidate(for: media.fileURL),
           kind != .image && kind != .document && kind != .video && kind != .audio {
            sharedTransitionTask?.cancel()
            sharedTransition.reset()
            resetTransitionAnimation()
            return
        }
        if let media = model.grid.immersivePhoto { prewarmDocument(for: media) }
        guard let photoID = model.grid.immersivePhotoID else { return }
        isExitPrepared = false

        // An in-flight viewport takes precedence over its saved bookmark.
        if sharedTransition.resumeOpening(photoID: photoID) {
            overlayOpacity = 1
            viewerOpacity = 0
            startFlightTask()
            return
        }
        // Resume directly at the bookmark. Keep the grid endpoint for
        // dismissal without flying the first-page cover over the saved page.
        if let media = model.grid.immersivePhoto, readingSession.bookmark(for: media.fileURL) != nil {
            sharedTransitionTask?.cancel()
            sharedTransition.reset()
            resetTransitionAnimation()
            if let source = transitionSource(for: photoID) {
                sharedTransition.begin(source)
                sharedTransition.settle()
                flightProgress = 1
            }
            return
        }
        if sharedTransition.source?.photoID != photoID || !sharedTransition.isFlying {
            guard let source = transitionSource(for: photoID)
            else {
                sharedTransition.reset()
                resetTransitionAnimation()
                return
            }
            sharedTransition.begin(source)
            beginTransitionAnimation()
        }
        startFlightTask()
    }

    func startFlightTask() {
        sharedTransitionTask?.cancel()
        sharedTransitionTask = Task { @MainActor in
            // 1. 等终点矩形。它由查看器容器一挂载就发布（用持久化像素尺寸，
            //    不依赖解码）；迟迟不来（查看器没排出来）就淡出让加载态接手。
            var waited = 0
            // Empty or unreadable documents have no page to measure.
            while !sharedTransition.hasDestination, !sharedTransition.destinationLoadFailed, waited < 30 {
                guard !Task.isCancelled else { return }
                try? await Task.sleep(nanoseconds: 16_000_000)
                waited += 1
            }
            guard !Task.isCancelled else { return }
            guard sharedTransition.hasDestination else {
                sharedTransition.finish()
                overlayOpacity = 0
                viewerOpacity = 1
                try? await Task.sleep(nanoseconds: 120_000_000)
                guard !Task.isCancelled else { return }
                sharedTransition.reset()
                resetTransitionAnimation()
                return
            }
            // A return interrupted by Return continues from the visible frame.
            let start = flightProgress
            await driveProgress(duration: PhotoViewerTransitionState.duration * (1 - start)) { t in
                flightProgress = start + (1 - start) * t
                #if DEBUG
                if AppRuntimeEnvironment.isUITesting() { sharedTransition.uiTestRecordFrame(t) }
                #endif
            }
            guard !Task.isCancelled else { return }
            // Reveal the mounted reader underneath the cover. Wait for its
            // display pass, bounded in case a hidden window never paints.
            let video = model.grid.immersivePhoto.map { LibraryMediaKind.candidate(for: $0.fileURL) == .video } == true
            if video || isImmersiveDocument {
                sharedTransition.finish()
                viewerOpacity = 1
                for _ in 0..<16 {
                    if video || sharedTransition.documentPainted { break }
                    try? await Task.sleep(for: .milliseconds(16))
                    guard !Task.isCancelled else { return }
                }
                await driveProgress(duration: MotionTiming.documentHandoff) { t in
                    overlayOpacity = 1 - t
                }
                guard !Task.isCancelled else { return }
                overlayOpacity = 0
                sharedTransition.settle()
                return
            }
            // 3. 等最终图（destinationImage 只在最终图就绪时发布）。飞行到位但
            //    图还没好时，覆盖层继续用缩略图占位（糊但不跳），不急着交接。
            var waitedImage = 0
            while sharedTransition.destinationImage == nil,
                  !sharedTransition.destinationLoadFailed, waitedImage < 1875 {
                guard !Task.isCancelled else { return }
                try? await Task.sleep(nanoseconds: 16_000_000)
                waitedImage += 1
            }
            guard !Task.isCancelled else { return }
            // 4. 先让查看器在覆盖层下完整绘制，下一帧再淡出覆盖层。
            // 两层同时降低不透明度会让画布透出，产生亮度闪烁。
            sharedTransition.finish()
            viewerOpacity = 1
            try? await Task.sleep(nanoseconds: 32_000_000)
            guard !Task.isCancelled else { return }
            await driveProgress(duration: MotionTiming.imageHandoff) { t in
                overlayOpacity = 1 - t
            }
            guard !Task.isCancelled else { return }
            overlayOpacity = 0
            // settle 而不是 reset：两端几何要留给关闭时飞回去用。
            sharedTransition.settle()
        }
    }

    /// 关闭大图。反向方向也要在卸载**之前**定下来：查看器一旦从视图树
    /// 里消失，那一帧就只剩网格，等 `onChange` 再回过头问"要不要飞回去"
    /// 已经晚了一帧，看到的就是硬切。
    ///
    /// 退出只在这里决策一次。`onChange` 那条兜底路径会看到同一个状态变化，
    /// 但它不该再改主意 —— 否则刚决定"淡出"的会被翻回"飞回旧位置"。
    func exitViewer() {
        guard model.grid.immersivePhotoID != nil else { return }
        PerformanceMetricsRecorder.shared.beginViewerExit()
        defer { model.grid.exitImmersive() }
        isExitPrepared = true

        guard !reduceMotion, sharedTransition.hasDestination,
              sharedTransition.source?.photoID == model.grid.immersivePhotoID else {
            // 开场就没有飞行（从列表或菜单打开、缩略图不在可见区）：
            // 原样交接，不留图层。
            sharedTransitionTask?.cancel()
            sharedTransition.reset()
            resetTransitionAnimation()
            return
        }

        if let photoID = model.grid.immersivePhotoID,
           let target = transitionSource(for: photoID) {
            // 用网格**当前**的位置，而不是打开那一刻记下的矩形。
            sharedTransition.retarget(target)
            let canvas = isImmersiveDocument
                ? (gridLayoutState.gridView as? NativePhotoCollectionView)?.visiblePhotoItem(for: photoID)?.thumbnailCanvasView : nil
            sharedTransition.reverse(hiding: canvas)
            // 覆盖层立刻在终点画好大图（瞬时），查看器卸载后无缝接管。
            overlayOpacity = 1
            startReverseTask()
            return
        }

        // 开场飞进来了，但现在找不到落点：查看器里换了照片、缩略图被滚出
        // 可见区、或者照片已经被删。飞向上一帧的位置会落在别人身上，
        // 所以留在原地淡出。
        startDissolveTask()
    }

    func startReverseTask() {
        sharedTransitionTask?.cancel()
        let startingProgress = flightProgress
        sharedTransitionTask = Task { @MainActor in
            // 反向飞行：手动逐帧驱动 flightProgress 1→0，覆盖层从大图缩回缩略图。
            await driveProgress(duration: PhotoViewerTransitionState.duration * startingProgress) { t in
                flightProgress = startingProgress * (1 - t)
            }
            guard !Task.isCancelled else { return }
            sharedTransition.finish()
            // 覆盖层已缩到缩略图位置，淡出后露出网格里同一张缩略图，无缝。
            await driveProgress(duration: MotionTiming.returnFade) { t in
                overlayOpacity = 1 - t
            }
            guard !Task.isCancelled else { return }
            sharedTransition.reset()
            resetTransitionAnimation()
        }
    }

    func startDissolveTask() {
        sharedTransitionTask?.cancel()
        sharedTransition.prepareDissolve()
        overlayOpacity = 1
        viewerOpacity = 0
        sharedTransitionTask = Task { @MainActor in
            // 覆盖层显示大图（isDissolving），原地淡出，露出网格。
            await driveProgress(duration: MotionTiming.dissolve) { t in
                overlayOpacity = 1 - t
            }
            guard !Task.isCancelled else { return }
            sharedTransition.reset()
            resetTransitionAnimation()
        }
    }

    /// 开始一次转场的动画状态：飞行进度归零、覆盖层立即显示（画缩略图）。
    func beginTransitionAnimation() {
        flightProgress = 0
        overlayOpacity = 1
        viewerOpacity = 0
    }

    /// 作废一次转场后，把动画进度与透明度一并归零，避免残留到下一次。
    func resetTransitionAnimation() {
        PerformanceMetricsRecorder.shared.finishViewerExit()
        flightProgress = 0
        overlayOpacity = 0
        viewerOpacity = 1
    }

    /// Advance by monotonic elapsed time. A busy frame skips ahead instead of
    /// extending the transition or replaying outdated geometry.
    @MainActor
    func driveProgress(duration: TimeInterval, onFrame: (CGFloat) -> Void) async {
        let start = CACurrentMediaTime()
        while !Task.isCancelled {
            let progress = MotionTiming.easedProgress(elapsed: CACurrentMediaTime() - start, duration: duration)
            onFrame(progress)
            if progress >= 1 { return }
            do { try await Task.sleep(for: .milliseconds(16)) } catch {
                // Task.sleep only throws CancellationError; end the frame loop
                // when the transition is cancelled.
                return
            }
        }
    }

    /// 打开和关闭共用同一个查询：两边必须指向同一份像素、同一个矩形，
    /// 否则反向会落到和正向不同的地方。
    ///
    /// 网格优先（`NSCollectionView` 的可见 item 是权威位置）；网格查不到时
    /// 走列表登记表。两者不会同时命中 —— 同一时刻只有一个浏览视图在屏幕上。
    func transitionSource(for photoID: UUID) -> PhotoViewerTransitionSource? {
        if let gridSource = (gridLayoutState.gridView as? NativePhotoCollectionView)?.sharedTransitionSource(for: photoID) {
            return gridSource
        }
        return listTransitionSources.source(for: photoID)
    }

    /// 查看器消失后的兜底。正常退出由 `exitViewer()` 决定并已经安排好动画，
    /// 这里只负责清理；走到这里说明退出不是从查看器发起的（切换浏览视图、
    /// 数据被清空、照片被删），没有可以飞回去的落点。
    func cancelSharedElementTransition() {
        if isExitPrepared {
            isExitPrepared = false
            return
        }
        sharedTransitionTask?.cancel()
        sharedTransitionTask = nil
        sharedTransition.reset()
        resetTransitionAnimation()
    }
}
