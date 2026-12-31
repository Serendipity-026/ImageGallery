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
