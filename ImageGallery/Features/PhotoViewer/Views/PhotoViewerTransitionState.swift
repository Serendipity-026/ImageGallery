//
//  PhotoViewerTransitionState.swift
//  ImageGallery
//
//  Observable state for the shared photo transition: registered thumbnail
//  sources and the in-flight flight/dissolve state driven by the host.
//

import AppKit
import SwiftUI

/// 列表视图的起点登记表。
///
/// 网格可以按 `NSCollectionView` 的可见 item 直接查，列表不行：行由 SwiftUI
/// `Table` 自己创建和复用，没有哪个对象可以被问"这张照片现在在哪"。所以让
/// 每个缩略图在布局和画面变化时主动登记，打开与关闭都按 photoID 取。
@Observable
final class PhotoListTransitionSources {
    private var entries: [UUID: PhotoViewerTransitionSource] = [:]
    private var urls: [UUID: URL] = [:]
    @ObservationIgnored private var warmupTask: Task<Void, Never>?

    func update(_ source: PhotoViewerTransitionSource, url: URL? = nil) {
        entries[source.photoID] = source
        if let url, urls[source.photoID] != url {
            urls[source.photoID] = url
            scheduleWarmup()
        }
    }

    /// 行离场就该被忘掉。留下过期矩形，关闭时会飞向一个已经不显示这张
    /// 照片的位置 —— 那比没有动画更像出错。
    func remove(_ photoID: UUID) {
        entries[photoID] = nil
        urls[photoID] = nil
        scheduleWarmup()
    }

    func removeAll() {
        entries.removeAll()
        urls.removeAll()
        warmupTask?.cancel()
    }

    func source(for photoID: UUID) -> PhotoViewerTransitionSource? {
        entries[photoID]
    }

    private func scheduleWarmup() {
        warmupTask?.cancel()
        let candidates = Array(urls.values.prefix(8))
        warmupTask = Task {
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            await ImageLoader.prefetchThumbnails(urls: candidates,
                maxPixelSize: PhotoViewerImageRequest.maxPixelSize,
                priority: .warmup, maximumConcurrentRequests: 1)
        }
    }
}

/// 转场状态。走环境下发：大图 Image 在 `PhotoDetailView` 内部很深的位置，
/// 逐层传参会污染十几层初始化签名。
@Observable
final class PhotoViewerTransitionState {
    private(set) var source: PhotoViewerTransitionSource?
    /// 终点由查看器测量后发布，global 坐标。
    private(set) var destinationGlobalRect: CGRect?
    /// 查看器为这张照片解码出来的位图。
    ///
    /// 用于判断查看器是否就绪，并在返回时提供清晰的起始画面。
    private(set) var destinationImage: NSImage?
    @ObservationIgnored private var documentSnapshot: (@MainActor () -> NSImage?)?
    struct OpeningPaper {
        let image: NSImage
        let viewport: CGRect
        let page: CGRect
        let preparedAt = ContinuousClock.now

        func opacity(progress: CGFloat) -> Double {
            // Late PDF rasterization cannot suddenly replace the cover.
            let elapsed = preparedAt.duration(to: .now)
            let age = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
            return min(MotionTiming.easedProgress(elapsed: age, duration: 0.08),
                       MotionTiming.easedProgress(elapsed: progress - 0.28, duration: 0.32))
        }
    }

    private(set) var openingPaper: OpeningPaper?
    var needsOpeningPaper: Bool {
        isFlying && !isReversing && cropsDocument && resumedPaper == nil && openingPaper == nil
    }

    func offerOpeningPaper(_ image: NSImage, viewport: CGRect, id: UUID, generation: Int) {
        guard needsOpeningPaper, self.generation == generation, source?.photoID == id,
              snapshotViewport == viewport, let page = destinationGlobalRect,
              viewport.width > 1, viewport.height > 1, page.intersects(viewport) else { return }
        openingPaper = OpeningPaper(image: image, viewport: viewport, page: page)
    }

    // Keep the reader slice separate from the original list/grid cover.
    // Reversing direction must preserve both crops and their blend.
    private var resumedPaper: NSImage?
    var usesPaperSnapshot: Bool {
        resumedPaper != nil || (isReversing && snapshotViewport != nil && destinationImage != nil)
    }
    private(set) var coveredPaperID: UUID?
    var documentSnapshotAvailable: Bool { documentSnapshot != nil }
    private(set) var cropsDocument = false
    private var snapshotViewport: CGRect?
    private(set) var documentPainted = false

    func markDocumentPainted(_ id: UUID, generation: Int) {
        guard self.generation == generation, source?.photoID == id, !isReversing else { return }
        documentPainted = true
    }

    func publishDocument(_ rect: CGRect, photoID: UUID, viewport: CGRect? = nil,
                         snapshot: (@MainActor () -> NSImage?)?) {
        guard source?.photoID == photoID, !isReversing, !isDissolving else { return }
        publishDestination(rect, image: nil, photoID: photoID)
        documentSnapshot = snapshot
        if snapshotViewport != viewport { openingPaper = nil }
        snapshotViewport = viewport
        cropsDocument = viewport != nil && resumedPaper == nil
    }

    private(set) var destinationLoadFailed = false
    /// 关闭大图时飞回缩略图。终点被清空前先置位，覆盖层才知道该往起点走。
    private(set) var isReversing = false
    private var reverseUsesThumbnail = false
    /// 原地淡出（没有可飞回的落点：缩略图滚出可见区、照片被删、换了照片）。
    /// 和 `isReversing` 一样需要覆盖层在查看器卸载后继续可见。
    private(set) var isDissolving = false
    /// 覆盖层正在替查看器画这张图。
    ///
    /// 查看器是立刻挂载并立刻画出整张大图的。若此时仍让它可见，看到的就是
    /// 「大图已经出现，另有一张小图叠在上面飞过来」——两个东西，而不是同一
    /// 张图在移动。所以飞行期间查看器内容必须让位：屏幕上只有覆盖层那一份
    /// 像素，落位后再交回去。
    private(set) var isFlying = false
    #if DEBUG
    private(set) var uiTestOverlayRendered = false
    private(set) var uiTestSawIntermediateFrame = false
    var uiTestReusedPDF = false
    private(set) var uiTestSharpAtLanding = false
    private(set) var uiTestDocumentCaptured = false
    private(set) var uiTestReverseStarted = false
    private(set) var uiTestResumed = false
    #endif
    /// 每次 `begin` 自增一次。覆盖层监听它来把飞行进度归零——用 photoID 做
    /// 监听在「淡出关闭后再次打开同一张照片」时不触发，flightProgress 会残留
    /// 在终点，第二次正向飞行就整个没了。
    private(set) var generation = 0

    static let duration: TimeInterval = {
        #if DEBUG
        if AppRuntimeEnvironment.isUITesting(),
           ProcessInfo.processInfo.arguments.contains("-uitest-slow-viewer-flight") { return 4 }
        #endif
        return MotionTiming.viewer
    }()

    var hasDestination: Bool { destinationGlobalRect != nil }

    var isActive: Bool { source != nil }

    /// 覆盖层该画哪一份位图。
    ///
    /// 正向（缩略图 → 大图）全程用缩略图：飞行到位后覆盖层仍是缩略图，
    /// 交接（finish）时让缩略图从不透明的查看器上方淡出，完成
    /// 「糊 → 清」的渐进过渡。若在这里一拿到最终图就替换，糊→清是瞬时的，
    /// 读作「变清晰闪」。
    ///
    /// 反向（大图 → 缩略图）与原地淡出必须用最终图：反向起点就是终点（大图），
    /// 覆盖层得先画出那张清晰的图再缩小，否则缩略图放大到满屏又缩回去，全程糊。
    var displayedImage: NSImage? {
        if let resumedPaper { return resumedPaper }
        return (isDissolving || (isReversing && !reverseUsesThumbnail))
            ? (destinationImage ?? source?.image) : source?.image
    }

    // The returning paper is the only visible copy until it lands. Never
    // retain an AppKit cell while the collection is free to recycle it.
    @ObservationIgnored private weak var coveredCanvas: NSView?

    private func revealCanvas() {
        coveredCanvas?.alphaValue = 1
        coveredCanvas = nil
        coveredPaperID = nil
    }

    func begin(_ source: PhotoViewerTransitionSource) {
        revealCanvas()
        #if DEBUG
        uiTestOverlayRendered = false
        uiTestSawIntermediateFrame = false
        uiTestReusedPDF = false
        uiTestSharpAtLanding = false
        uiTestDocumentCaptured = false
        uiTestReverseStarted = false
        uiTestResumed = false
        #endif
        self.source = source
        openingPaper = nil
        resumedPaper = nil
        destinationGlobalRect = nil
        destinationImage = nil
        documentPainted = false
        snapshotViewport = nil
        documentSnapshot = nil
        cropsDocument = false
        destinationLoadFailed = false
        isReversing = false
        reverseUsesThumbnail = false
        isDissolving = false
        isFlying = true
        generation += 1
    }

    /// Return during dismissal keeps the exact pixels and geometry on screen.
    /// The remounted viewer must still publish its own decoded image.
    func resumeOpening(photoID: UUID) -> Bool {
        guard isReversing, let source, source.photoID == photoID,
              let rect = destinationGlobalRect, let image = displayedImage else { return false }
        if usesPaperSnapshot {
            begin(source)
            resumedPaper = image
        } else {
            begin(PhotoViewerTransitionSource(
                photoID: photoID, image: image, screenRect: source.screenRect,
                cornerRadius: source.cornerRadius, fillsFrame: source.fillsFrame
            ))
        }
        destinationGlobalRect = rect
        #if DEBUG
        uiTestResumed = true
        #endif
        return true
    }

    /// 关闭：让仍在覆盖层上的那张图飞回它来的缩略图。
    /// 只有两端都量过（进得来）才反向，否则直接淡出。
    func reverse(hiding canvas: NSView? = nil) {
        guard source != nil, destinationGlobalRect != nil else { return }
        #if DEBUG
        if AppRuntimeEnvironment.isUITesting() { uiTestReverseStarted = true }
        #endif
        // 反向缩放由宿主手动逐帧驱动（flightProgress 1→0），这里只置位意图。
        // 覆盖层的可见度和不透明度由宿主的 @State（overlayOpacity）控制。
        if !isFlying, let image = documentSnapshot?() {
            resumedPaper = nil
            destinationImage = image
            destinationGlobalRect = snapshotViewport ?? destinationGlobalRect
            cropsDocument = false
            #if DEBUG
            uiTestDocumentCaptured = true
            #endif
        }
        reverseUsesThumbnail = isFlying
        isReversing = true
        if usesPaperSnapshot || (isFlying && cropsDocument) {
            coveredPaperID = source?.photoID
            coveredCanvas = canvas
            canvas?.alphaValue = 0
        }
    }

    /// 没有可用落点时退出（缩略图已经滚出可见区、照片被删掉、或者换了照片）：
    /// 图留在原地淡出。硬飞回一个不存在的位置，会落在别的格子上，比直接
    /// 淡出更像是出错了。
    func prepareDissolve() {
        isFlying = false
        isReversing = false
        reverseUsesThumbnail = false
        isDissolving = true
    }

    /// 同一张照片只接受第一次发布；之后窗口尺寸变化不再触发飞行。
    func publishDestination(_ rect: CGRect, image: NSImage?, photoID: UUID) {
        guard !isReversing, !isDissolving, source?.photoID == photoID else { return }
        // 矩形：飞行途中只采信第一次（半路改道比终点差几个点更显眼）；
        // 落位之后继续更新——窗口缩放、工具栏显隐都会改变它，关闭时要按
        // 变化后的位置起飞，否则图会从它已经不在的地方飞回来。
        if !isFlying || destinationGlobalRect == nil {
            destinationGlobalRect = rect
        }
        // 位图：任何时候到达都采信。它要等解码完成才补上——飞行途中覆盖层
        // 正向仍保留缩略图，落位后淡出；反向则用最终图起飞。
        if let image {
            destinationImage = image
        }
    }

    /// 关闭前重新量目标缩略图。
    ///
    /// 打开那一刻记下的屏幕矩形只是当时的位置：查看器开着的时候网格可能被
    /// 滚动、窗口可能被缩放、侧栏可能收放。用旧矩形飞回去，图会落在别的
    /// 格子身上 —— 所以关闭时以网格当前的状态为准。
    func retarget(_ updated: PhotoViewerTransitionSource) {
        guard let source, source.photoID == updated.photoID else { return }
        self.source = isFlying
            ? PhotoViewerTransitionSource(photoID: updated.photoID, image: source.image,
                screenRect: updated.screenRect, cornerRadius: updated.cornerRadius, fillsFrame: updated.fillsFrame)
            : updated
    }

    func markDestinationLoadFailed(photoID: UUID) {
        guard source?.photoID == photoID else { return }
        destinationLoadFailed = true
    }

    /// 照片在查看器里换了（翻页、胶片带），本次转场立刻作废，
    /// 否则上一张的图会盖在新照片上。
    func invalidate(ifNot photoID: UUID?) {
        guard let source, source.photoID != photoID else { return }
        reset()
    }

    func finish() {
        revealCanvas()
        // 只结束飞行（查看器恢复可交互）。交叉淡化的不透明度由宿主的
        // @State（overlayOpacity / viewerOpacity）手动逐帧驱动。
        isFlying = false
    }

    /// 一次飞行结束。两端几何**留着**：关闭大图时要按原路飞回去，
    /// 而位图本来就是网格正在显示的那一份，不额外占内存。
    /// 之前在这里把几何一起清掉，导致 `hasDestination` 永远是 false，
    /// 反向飞行从来没有真正跑起来过。
    func settle() {
        revealCanvas()
        openingPaper = nil
        resumedPaper = nil
        isReversing = false
        isDissolving = false
        isFlying = false
    }

    /// 作废整次转场（换了照片、打开失败）。几何一起清，
    /// 否则下一次会拿上一张的矩形去飞。
    func reset() {
        settle()
        source = nil
        destinationGlobalRect = nil
        destinationImage = nil
        documentPainted = false
        snapshotViewport = nil
        documentSnapshot = nil
        cropsDocument = false
        destinationLoadFailed = false
    }
}

#if DEBUG
extension PhotoViewerTransitionState {
    func uiTestMarkOverlayRendered() {
        uiTestOverlayRendered = true
    }

    func uiTestRecordFrame(_ progress: CGFloat) {
        if progress > 0 && progress < 1 { uiTestSawIntermediateFrame = true }
        if progress == 1 {
            uiTestSharpAtLanding = (openingPaper?.opacity(progress: progress) ?? 0) >= 0.95
        }
    }
}
#endif
