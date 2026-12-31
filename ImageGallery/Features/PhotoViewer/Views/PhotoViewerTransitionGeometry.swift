//
//  PhotoViewerTransitionGeometry.swift
//  ImageGallery
//
//  Pure geometry shared by the thumbnail-to-viewer transition: source rect and
//  interpolation between the thumbnail frame and the landed viewer frame.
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
