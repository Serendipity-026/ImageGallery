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
}

/// 列表视图的起点登记表。
///
/// 网格可以按 `NSCollectionView` 的可见 item 直接查，列表不行：行由 SwiftUI
/// `Table` 自己创建和复用，没有哪个对象可以被问"这张照片现在在哪"。所以让
/// 每个缩略图在布局和画面变化时主动登记，打开与关闭都按 photoID 取。
@Observable
final class PhotoListTransitionSources {
    private var entries: [UUID: PhotoViewerTransitionSource] = [:]

    func update(_ source: PhotoViewerTransitionSource) {
        entries[source.photoID] = source
    }

    /// 行离场就该被忘掉。留下过期矩形，关闭时会飞向一个已经不显示这张
    /// 照片的位置 —— 那比没有动画更像出错。
    func remove(_ photoID: UUID) {
        entries[photoID] = nil
    }

    func removeAll() {
        entries.removeAll()
    }

    func source(for photoID: UUID) -> PhotoViewerTransitionSource? {
        entries[photoID]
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
    /// 覆盖层不能一直用缩略图：它是两百来像素的东西，放大到满屏就是糊的，
    /// 而落位那一刻查看器交回的是原图 —— 位置没变，内容却从糊变清，
    /// 看起来正好像「闪了一下」。所以一旦查看器解码完成，覆盖层就换成
    /// 它那份，让飞行全程和两端都是同一份像素。
    private(set) var destinationImage: NSImage?
    private(set) var opacity: Double = 0
    /// 关闭大图时飞回缩略图。终点被清空前先置位，覆盖层才知道该往起点走。
    private(set) var isReversing = false
    /// 覆盖层正在替查看器画这张图。
    ///
    /// 查看器是立刻挂载并立刻画出整张大图的。若此时仍让它可见，看到的就是
    /// 「大图已经出现，另有一张小图叠在上面飞过来」——两个东西，而不是同一
    /// 张图在移动。所以飞行期间查看器内容必须让位：屏幕上只有覆盖层那一份
    /// 像素，落位后再交回去。
    private(set) var isFlying = false

    static let duration: TimeInterval = 0.28

    var hasDestination: Bool { destinationGlobalRect != nil }

    var isActive: Bool { source != nil }

    /// 查看器内容的可见度。封面由覆盖层负责，内容在此期间为 0。
    var viewerOpacity: Double { isFlying ? 0 : 1 }

    /// 覆盖层该画哪一份位图。查看器那份一到手就用它。
    var displayedImage: NSImage? { destinationImage ?? source?.image }

    func begin(_ source: PhotoViewerTransitionSource) {
        self.source = source
        destinationGlobalRect = nil
        destinationImage = nil
        isReversing = false
        isFlying = true
        opacity = 1
    }

    /// 关闭：让仍在覆盖层上的那张图飞回它来的缩略图。
    /// 只有两端都量过（进得来）才反向，否则直接淡出。
    func reverse() {
        guard source != nil, destinationGlobalRect != nil else { return }
        // 打开结束后覆盖层一直是透明的，这里要立刻接上，不能淡入：
        // 那一帧查看器正在消失，淡入会让中间空一下。
        opacity = 1
        // 反向缩放必须放进显式动画事务。之前只靠覆盖层 `.animation(value: rect)`
        // 的隐式插值：settle 后 opacity 归零、rect 停在终点，反向那一刻 opacity
        // 瞬时回 1 且 rect 跳到起点，两个变化跨事务叠在一起，SwiftUI 直接落位，
        // 缩回动画整个丢失。把 `isReversing` 的变化放进 withAnimation，rect 从
        // 终点到起点的过渡就有明确可插值的旧值。
        withAnimation(.easeInOut(duration: Self.duration)) {
            isReversing = true
        }
    }

    /// 没有可用落点时退出（缩略图已经滚出可见区、照片被删掉、或者换了照片）：
    /// 图留在原地淡出。硬飞回一个不存在的位置，会落在别的格子上，比直接
    /// 淡出更像是出错了。
    func prepareDissolve() {
        isFlying = false
        isReversing = false
        opacity = 1
    }

    /// 同一张照片只接受第一次发布；之后窗口尺寸变化不再触发飞行。
    func publishDestination(_ rect: CGRect, image: NSImage?, photoID: UUID) {
        guard let source, source.photoID == photoID else { return }
        // 飞行途中不接受第二次：半路改道比终点差几个点更显眼。
        // 落位之后却必须继续接受 —— 窗口缩放、工具栏显隐都会改变这个矩形，
        // 而关闭时要按变化后的位置起飞，否则图会从它已经不在的地方飞回来。
        if isFlying, destinationGlobalRect != nil { return }
        destinationGlobalRect = rect
        if let image {
            // 位图和矩形一起换。只换框不换图会让放大后的缩略图继续糊着，
            // 只换图不换框则会让画面和位置错开。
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
        self.source = updated
    }

    /// 照片在查看器里换了（翻页、胶片带），本次转场立刻作废，
    /// 否则上一张的图会盖在新照片上。
    func invalidate(ifNot photoID: UUID?) {
        guard let source, source.photoID != photoID else { return }
        reset()
    }

    func finish() {
        // 交接与淡出必须同一帧、同一个动画：此刻覆盖层和查看器的图占着
        // 同一个矩形，一边出现一边消失看不出接缝。之前把它们分开写——
        // 先瞬时切 `viewerOpacity` 再动画淡出覆盖层——会在中间某一帧让
        // 查看器已经可见而覆盖层还没退场，两套像素短暂叠加，边缘的
        // fill/fit 差异就露出来，读作「闪一下」。同步交叉淡化才无缝。
        withAnimation(.easeOut(duration: 0.12)) {
            isFlying = false
            opacity = 0
        }
    }

    /// 一次飞行结束。两端几何**留着**：关闭大图时要按原路飞回去，
    /// 而位图本来就是网格正在显示的那一份，不额外占内存。
    /// 之前在这里把几何一起清掉，导致 `hasDestination` 永远是 false，
    /// 反向飞行从来没有真正跑起来过。
    func settle() {
        isReversing = false
        isFlying = false
        opacity = 0
    }

    /// 作废整次转场（换了照片、打开失败）。几何一起清，
    /// 否则下一次会拿上一张的矩形去飞。
    func reset() {
        settle()
        source = nil
        destinationGlobalRect = nil
        destinationImage = nil
    }
}

/// 只负责画那一张正在飞行的图。图像来自缩略图 cell，不解码、不请求。
struct PhotoViewerSharedTransitionOverlay: View {
    let state: PhotoViewerTransitionState
    /// 起点可能早于查看器就绪（双击时先算好），那一刻还不该画：
    /// 否则图会孤零零浮在网格上等查看器出现。
    var isVisible: Bool = true
    /// 覆盖层自己的屏幕矩形；窗口移动、缩放都会跟着更新。
    @State private var containerScreenRect: CGRect = .zero
    /// 起点是否已经单独占用过一帧。
    ///
    /// 查看器的图可能同步就绪，终点在覆盖层第一次出现的**同一帧**就发布了。
    /// 直接采信它，图像会从终点尺寸开始 —— 看到的是瞬移而不是飞行。
    @State private var hasSettledStartFrame = false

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
                }
                let holdsStart = state.isReversing || !hasSettledStartFrame
                let rect = holdsStart ? start : (target ?? start)
                let cornerRadius = (holdsStart || target == nil) ? source.cornerRadius : 0
                // 位图优先用查看器解码出来的那份：缩略图放大到满屏是糊的，
                // 落位那一下会从糊变清，像是内容跳了一下。
                let image = state.displayedImage ?? source.image

                Image(nsImage: image)
                    .resizable()
                    // 与查看器一致：等比缩放（fit）。fill 会在飞行途中把图
                    // 放大裁切——两端 rect 都是图片比例，但线性插值的中间帧
                    // 比例会偏离，fill 就裁掉边缘；落位时查看器是 fit 的完整
                    // 图，边缘内容突然多出来，读作「闪」。fit 全程不裁切。
                    .aspectRatio(contentMode: .fit)
                    .frame(width: max(rect.width, 0), height: max(rect.height, 0))
                    .clipShape(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    )
                    .position(x: rect.midX, y: rect.midY)
                    .opacity(state.opacity)
                    .animation(
                        .easeInOut(duration: PhotoViewerTransitionState.duration),
                        value: state.isReversing
                    )
                    .animation(
                        .easeInOut(duration: PhotoViewerTransitionState.duration),
                        value: rect
                    )
                    .animation(
                        .easeInOut(duration: PhotoViewerTransitionState.duration),
                        value: cornerRadius
                    )
            }
        }
        .background(ScreenRectReader { containerScreenRect = $0 })
        .task(id: state.source?.photoID) {
            hasSettledStartFrame = false
            // 一帧的时间，够起点先画出来；终点若已经就绪，下一帧再交棒。
            try? await Task.sleep(nanoseconds: 16_000_000)
            hasSettledStartFrame = true
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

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

        func report() {
            guard let window else { return }
            let onScreen = window.convertToScreen(convert(bounds, to: nil))
            guard onScreen != lastReported else { return }
            lastReported = onScreen
            onChange?(onScreen)
        }
    }
}
