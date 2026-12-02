//
//  PDFPageCounterView.swift
//  ImageGallery
//
//  Bottom "page 3 / 12" reading chip for PDF documents in the immersive viewer.
//

import SwiftUI

/// 底部 "第 3 页 / 共 12 页" 阅读位置 chip。
///
/// 与图片查看器的 `PhotoBottomCounterView` 使用同一位置（底部居中）与视觉，
/// 但阅读页码属于持续状态，所以常驻显示、不依赖鼠标悬停。
struct PDFPageCounterView: View {
    let position: PDFPagePosition
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(
            Copy.viewerPDFPagePosition(
                current: position.currentPageNumber,
                total: position.pageCount
            )
        )
        .font(Typography.chromeIndex)
        .foregroundStyle(Surface.textPrimary)
        // 页码变化与图片计数一样是位置反馈，不带动画时仍然是状态。
        .contentTransition(reduceMotion ? .identity : .numericText())
        .animation(
            Animations.resolved(Animations.selectionFeedback, reduceMotion: reduceMotion),
            value: position.currentPageNumber
        )
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .viewerChromeCapsuleSurface()
        .accessibilityLabel(
            Copy.a11yViewerPDFPagePosition(
                current: position.currentPageNumber,
                total: position.pageCount
            )
        )
        // 页码是反馈，不是操作；底部画布手势保持原生命中区域。
        .allowsHitTesting(false)
    }
}
