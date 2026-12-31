//
//  PhotoViewerSharedTransition.swift
//  ImageGallery
//
//  Thumbnail-to-viewer shared element transition.
//
//  打开大图时，同一张照片从缩略图在屏幕上的位置和尺寸，连续放大到查看器里
//  的位置和尺寸。动画画的就是网格 cell 此刻正在显示的那一份位图，不重新
//  解码，也不换图像实例，所以中途不会闪白或跳变。
//
//  两端几何都是量出来的：
//  - 起点：AppKit 网格里 image view 的实际 frame，换算到屏幕坐标；
//  - 终点：SwiftUI 大图 Image 的 `.frame(in: .global)`。
//  屏幕矩形只在起点一侧用于定标（覆盖层同时知道自己屏幕矩形和 global 原点），
//  之后两端都落在 SwiftUI 的 global 坐标里，不依赖标题栏或工具栏高度。
//

import AppKit
import SwiftUI

/// 一次转场的起点，全部取自屏幕上已经画出来的像素。
struct PhotoViewerTransitionSource: Equatable {
    let photoID: UUID
    let image: NSImage
    /// 缩略图内容（不是 cell）的屏幕矩形。
    let screenRect: CGRect
    let cornerRadius: CGFloat
    var fillsFrame: Bool = false
}

/// 坐标系换算。纯函数，单独验：窗口位置、标题栏高度都不该改变结果。
enum PhotoViewerTransitionGeometry {
    /// 把屏幕矩形换算成 `container` 内的局部矩形（左上原点、y 向下）。
    static func localRect(for source: CGRect, inside container: CGRect) -> CGRect {
        guard container.width > 0, container.height > 0 else { return .zero }
        return CGRect(
            x: source.minX - container.minX,
            y: container.maxY - source.maxY,
            width: source.width,
            height: source.height
        )
    }

    /// global 坐标 → 覆盖层局部坐标。
    static func localRect(forGlobal source: CGRect, origin: CGPoint) -> CGRect {
        CGRect(
            x: source.minX - origin.x,
            y: source.minY - origin.y,
            width: source.width,
            height: source.height
        )
    }

    /// 起点是否值得动画：缩略图已经滚出屏幕或被完全遮住时，直接淡入更诚实。
    static func isAnimatable(from source: CGRect, inside container: CGRect) -> Bool {
        guard source.width >= 1, source.height >= 1 else { return false }
        return container.intersects(source)
    }

    /// Preserve the list's centered square crop at the source, then reveal
    /// the page from the top. Interpolate image bounds, not fit/fill scales
    /// computed from a changing aspect ratio.
    static func pageFrame(image: CGSize, source: CGSize, target: CGSize, fillsSource: Bool, progress: CGFloat) -> CGRect {
        let w = max(1, image.width)
        let h = max(1, image.height)
        let start = fillsSource ? max(source.width / w, source.height / h) : min(source.width / w, source.height / h)
        let end = max(target.width / w, target.height / h)
        let from = CGRect(x: (source.width - w * start) / 2, y: (source.height - h * start) / 2,
                          width: w * start, height: h * start)
        let to = CGRect(x: (target.width - w * end) / 2, y: 0, width: w * end, height: h * end)
        return lerp(from, to, progress)
    }

    // Start at the cell's exact crop. Before blending in the viewport,
    // make both layers cover the moving clip, including its bottom edge.
    static func openingFrame(cover: CGRect, landed: CGRect, target: CGSize,
                             clip: CGSize, progress: CGFloat) -> CGRect {
        let factor = max(clip.width / max(1, target.width), clip.height / max(1, target.height))
        let filled = CGRect(x: (clip.width - landed.width * factor) / 2, y: 0,
                            width: landed.width * factor, height: landed.height * factor)
        return lerp(cover, filled, MotionTiming.easedProgress(elapsed: progress, duration: 0.28))
    }

    // The PDF viewport includes gutters. Map the measured page, rather
    // than the whole PDFView, onto the flying rectangle without stretching.
    static func previewFrame(viewport: CGRect, page: CGRect, cover: CGRect, landedCover: CGRect) -> CGRect {
        // The outer clip changes aspect during flight. Follow the full
        // paper's transform so text and edges coincide throughout the blend.
        let scale = cover.width / max(1, landedCover.width)
        return CGRect(x: cover.midX + (viewport.minX - page.midX) * scale,
                      y: cover.minY + (viewport.minY - page.minY) * scale,
                      width: viewport.width * scale, height: viewport.height * scale)
    }

    /// 线性插值两个矩形。飞行进度由覆盖层自己的 @State 承载，
    /// 每帧按这个函数算出当前 rect，交给 SwiftUI 渲染。
    static func lerp(_ a: CGRect, _ b: CGRect, _ t: CGFloat) -> CGRect {
        let t = min(max(t, 0), 1)
        return CGRect(
            x: a.minX + (b.minX - a.minX) * t,
            y: a.minY + (b.minY - a.minY) * t,
            width: a.width + (b.width - a.width) * t,
            height: a.height + (b.height - a.height) * t
        )
    }
}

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

/// 只负责画那一张正在飞行的图。图像来自缩略图 cell，不解码、不请求。
struct PhotoViewerSharedTransitionOverlay: View {
    let state: PhotoViewerTransitionState
    /// 起点可能早于查看器就绪（双击时先算好），那一刻还不该画：
    /// 否则图会孤零零浮在网格上等查看器出现。
    var isVisible: Bool = true
    /// 飞行进度：0 = 起点（缩略图），1 = 终点（大图）。
    ///
    /// 由宿主手动逐帧驱动（driveProgress），覆盖层只按传入值渲染。不用
    /// withAnimation / .animation(value:)：它们在 @Observable + 跨层结构里
    /// 拿不到事务、值直接落位，是历次「闪」的根源。
    let flightProgress: CGFloat
    /// 覆盖层透明度。由宿主手动逐帧驱动（与查看器 opacity 同循环交叉淡化）。
    let overlayOpacity: Double
    /// 覆盖层自己的屏幕矩形；窗口移动、缩放都会跟着更新。
    @State private var containerScreenRect: CGRect = .zero

    var body: some View {
        GeometryReader { proxy in
            let origin = proxy.frame(in: .global).origin
            // 容器矩形要等到第一次 layout 才量得出来。在那之前 `localRect`
            // 会算出 (0,0,0,0)，画出来就等于让图从窗口左上角飞进来 ——
            // 所以宁可这一帧什么都不画。
            //
            // 注意这里**不能**用 `opacity > 0` 作为是否画图的条件：打开结束后
            // `settle` 会把 opacity 归零，若因此把 Image 移出视图树，反向飞行时
            // 它重新插入，`rect` 直接落在缩略图位置，中间没有可插值的旧值，
            // 「大图 → 缩略图」的动画就整个没了。让 Image 常驻、用 opacity 控制
            // 可见性，反向才能从 target 平滑缩回 start。
            if isVisible, let source = state.source, containerScreenRect != .zero {
                let start = PhotoViewerTransitionGeometry.localRect(
                    for: source.screenRect,
                    inside: containerScreenRect
                )
                let target = state.destinationGlobalRect.map {
                    PhotoViewerTransitionGeometry.localRect(forGlobal: $0, origin: origin)
                } ?? start
                flight(source: source, start: start, target: target)
            }
        }
        .background(ScreenRectReader { containerScreenRect = $0 })
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // Keep the actual drawing path testable without a live NSWindow.
    func flight(source: PhotoViewerTransitionSource, start: CGRect, target: CGRect) -> some View {
        let t = min(max(flightProgress, 0), 1)
        let rect = PhotoViewerTransitionGeometry.lerp(start, target, t)
        let cornerRadius = source.cornerRadius * (1 - t)
        // PDF 首屏按实际可见区域由顶部裁切。返回时先保留当前阅读画面。
        let image = state.displayedImage ?? source.image
        let imageSize = image.size
        let fitScale = min(rect.width / max(imageSize.width, 1), rect.height / max(imageSize.height, 1))
        let fillScale = max(rect.width / max(imageSize.width, 1), rect.height / max(imageSize.height, 1))
        let initialScale = source.fillsFrame ? fillScale : fitScale
        let scale = state.usesPaperSnapshot ? fillScale : initialScale + (fitScale - initialScale) * t
        let page = state.cropsDocument || state.usesPaperSnapshot
            ? PhotoViewerTransitionGeometry.pageFrame(image: source.image.size, source: start.size,
                                                       target: target.size, fillsSource: source.fillsFrame, progress: t)
            : nil
        let landed = PhotoViewerTransitionGeometry.pageFrame(image: source.image.size,
            source: start.size, target: target.size, fillsSource: source.fillsFrame, progress: 1)
        let opening = state.cropsDocument ? page.map {
            PhotoViewerTransitionGeometry.openingFrame(cover: $0, landed: landed,
                target: target.size, clip: rect.size, progress: t)
        } : nil
        let returning = state.usesPaperSnapshot ||
            (state.isReversing && state.destinationImage != nil && state.documentSnapshotAvailable)
        return Image(nsImage: image)
            .resizable()
            .interpolation(.high)
            .frame(width: opening?.width ?? max(imageSize.width * scale, 0),
                   height: opening?.height ?? max(imageSize.height * scale, 0))
            .offset(y: opening?.minY ?? 0)
            .frame(width: max(rect.width, 0), height: max(rect.height, 0),
                   alignment: opening == nil ? .center : .top)
            .overlay {
                if let preview = state.openingPaper, let opening {
                    let frame = PhotoViewerTransitionGeometry.previewFrame(viewport: preview.viewport,
                        page: preview.page, cover: opening, landedCover: landed)
                    // Exclude PDFKit's margins and any neighboring page.
                    let paper = PhotoViewerTransitionGeometry.previewFrame(viewport: preview.page,
                        page: preview.page, cover: opening, landedCover: landed)
                    Image(nsImage: preview.image)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: frame.width, height: frame.height)
                        .offset(x: frame.minX - paper.minX, y: frame.minY - paper.minY)
                        .frame(width: paper.width, height: paper.height, alignment: .topLeading)
                        .clipped()
                        .position(x: paper.midX, y: paper.midY)
                        .opacity(preview.opacity(progress: t))
                } else if returning {
                    if let page {
                        // The last part of the flight is the exact library cover.
                        Image(nsImage: source.image)
                            .resizable()
                            .interpolation(.high)
                            .frame(width: page.width, height: page.height)
                            .position(x: page.midX, y: page.midY)
                            .opacity(min(1, max(0, (0.45 - t) / 0.35)))
                    } else {
                        Image(nsImage: source.image)
                            .resizable()
                            .scaledToFit()
                            .opacity(min(1, max(0, 1 - t * 3)))
                    }
                }
            }
            .clipShape(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            // Fade the finished flight as one surface. Applying the fade
            // independently lets the hidden cover (or returning page)
            // bleed through at half opacity even when both endpoints match.
            .compositingGroup()
            .position(x: rect.midX, y: rect.midY)
            .opacity(overlayOpacity)
            #if DEBUG
            .onChange(of: state.generation, initial: true) { _, _ in
                if AppRuntimeEnvironment.isUITesting() {
                    state.uiTestMarkOverlayRendered()
                }
            }
            #endif
            // 不挂 .animation：flightProgress 和 overlayOpacity 都由宿主
            // 手动逐帧驱动（driveProgress），这里只做纯渲染。隐式动画
            // （withAnimation / .animation(value:)）在 @Observable + 跨层
            // 结构里多次失效（值直接落位、跨事务不插值），是历次「闪」的
            // 根源，全部弃用。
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

/// 报告宿主 NSView 的屏幕矩形。SwiftUI 的 `.global` 以窗口内某个原点为准，
/// 各系统版本的窗口装饰不同，所以不拿它当跨系统基准。
struct ScreenRectReader: NSViewRepresentable {
    let onChange: (CGRect) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = ReportingView()
        view.onChange = onChange
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        guard let view = view as? ReportingView else { return }
        view.onChange = onChange
        view.report()
    }

    final class ReportingView: NSView {
        var onChange: ((CGRect) -> Void)?
        private var lastReported: CGRect = .zero

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            report()
        }

        override func layout() {
            super.layout()
            report()
        }

        private var reportPending = false

        func report() {
            // AppKit layout can run inside updateNSView. Publish only the final
            // attached frame after SwiftUI finishes the current update.
            guard window != nil, !reportPending else { return }
            reportPending = true
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.reportPending = false
                guard let window = self.window else { return }
                let frame = window.convertToScreen(self.convert(self.bounds, to: nil))
                guard frame != self.lastReported else { return }
                self.lastReported = frame
                self.onChange?(frame)
            }
        }
    }
}
