//
//  PDFPageCounterView.swift
//  ImageGallery
//
//  Bottom "page 3 / 12" reading chip for PDF documents in the immersive viewer.
//

import SwiftUI

/// 底部 "第 3 页 / 共 12 页" 阅读位置 chip。
///
/// 图片序号显示在窗口标题中。PDF 页码是持续阅读状态，常驻底部。
struct PDFPageCounterView: View {
    let position: PDFPagePosition
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let total = position.pageCount
        ZStack(alignment: .trailing) {
            // Reserve the final page's width so the separator stays still across 9 → 10.
            Text(Copy.Detail.viewerPDFPagePosition(current: total, total: total))
                .hidden()
                .accessibilityHidden(true)
            Text(Copy.Detail.viewerPDFPagePosition(current: position.currentPageNumber, total: total))
                .contentTransition(reduceMotion ? .identity : .numericText())
                .animation(
                    Animations.resolved(Animations.selectionFeedback, reduceMotion: reduceMotion),
                    value: position.currentPageNumber
                )
        }
        .font(Typography.chromeIndex)
        .foregroundStyle(Surface.textPrimary)
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.sm)
        .viewerChromeCapsuleSurface()
        .accessibilityLabel(
            Copy.Accessibility.a11yViewerPDFPagePosition(
                current: position.currentPageNumber,
                total: position.pageCount
            )
        )
        // 页码是反馈，不是操作；底部画布手势保持原生命中区域。
        .allowsHitTesting(false)
    }
}
