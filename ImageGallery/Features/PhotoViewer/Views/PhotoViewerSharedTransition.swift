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

/// 转场状态。走环境下发：大图 Image 在 `PhotoDetailView` 内部很深的位置，
/// 逐层传参会污染十几层初始化签名。
@Observable
final class PhotoViewerTransitionState {
    private(set) var source: PhotoViewerTransitionSource?
    /// 终点由查看器测量后发布，global 坐标。
    private(set) var destinationGlobalRect: CGRect?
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

    func begin(_ source: PhotoViewerTransitionSource) {
        self.source = source
        destinationGlobalRect = nil
        isReversing = false
        isFlying = true
        opacity = 1
    }

    /// 关闭：让仍在覆盖层上的那张图飞回它来的缩略图。
    /// 只有两端都量过（进得来）才反向，否则直接淡出。
    func reverse() {
        guard source != nil, destinationGlobalRect != nil else { return }
        isReversing = true
        // 打开结束后覆盖层一直是透明的，这里要立刻接上，不能淡入：
        // 那一帧查看器正在消失，淡入会让中间空一下。
        opacity = 1
    }

    /// 同一张照片只接受第一次发布；之后窗口尺寸变化不再触发飞行。
    func publishDestination(_ rect: CGRect, photoID: UUID) {
        guard let source, source.photoID == photoID, destinationGlobalRect == nil else { return }
        destinationGlobalRect = rect
    }

    /// 照片在查看器里换了（翻页、胶片带），本次转场立刻作废，
    /// 否则上一张的图会盖在新照片上。
    func invalidate(ifNot photoID: UUID?) {
        guard let source, source.photoID != photoID else { return }
        reset()
    }

    func finish() {
        // 交接与淡出必须同一帧：此刻覆盖层和查看器的图占着同一个矩形，
        // 一边出现一边消失看不出接缝，只有极短的交叉淡化。
        isFlying = false
        withAnimation(.easeOut(duration: 0.12)) {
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

    var body: some View {
        GeometryReader { proxy in
            let origin = proxy.frame(in: .global).origin
            // 容器矩形要等到第一次 layout 才量得出来。在那之前 `localRect`
            // 会算出 (0,0,0,0)，画出来就等于让图从窗口左上角飞进来 ——
            // 所以宁可这一帧什么都不画。
            //
            // `opacity > 0` 让静止期间的覆盖层彻底不参与合成：一次飞行结束后
            // 几何还要留着（关闭时飞回去用），但图本身不该一直挂在最上层。
            if isVisible, state.opacity > 0, let source = state.source, containerScreenRect != .zero {
                let start = PhotoViewerTransitionGeometry.localRect(
                    for: source.screenRect,
                    inside: containerScreenRect
                )
                let target = state.destinationGlobalRect.map {
                    PhotoViewerTransitionGeometry.localRect(forGlobal: $0, origin: origin)
                }
                let rect = state.isReversing ? start : (target ?? start)
                let cornerRadius = (state.isReversing || target == nil) ? source.cornerRadius : 0

                Image(nsImage: source.image)
                    .resizable()
                    // 与网格一致：铺满裁切，飞行的图和缩略图是同一份像素
                    .aspectRatio(contentMode: .fill)
                    .frame(width: max(rect.width, 0), height: max(rect.height, 0))
                    .clipShape(
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    )
                    .position(x: rect.midX, y: rect.midY)
                    .opacity(state.opacity)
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
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 报告宿主 NSView 的屏幕矩形。SwiftUI 的 `.global` 以窗口内某个原点为准，
/// 各系统版本的窗口装饰不同，所以不拿它当跨系统基准。
private struct ScreenRectReader: NSViewRepresentable {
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
