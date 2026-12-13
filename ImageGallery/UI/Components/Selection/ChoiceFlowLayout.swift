//
//  ChoiceFlowLayout.swift
//  ImageGallery
//
//  Wraps variable-width choice controls onto as many lines as the inspector
//  column needs. Shared by the filter inspector and the detail inspector so
//  both fields wrap, measure, and space chips identically.
//

import SwiftUI

struct ChoiceFlowLayout: Layout {
    let spacing: CGFloat
    let lineSpacing: CGFloat

    private func size(of subview: LayoutSubview, availableWidth: CGFloat) -> CGSize {
        subview.sizeThatFits(
            ProposedViewSize(width: min(160, availableWidth), height: nil)
        )
    }

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        let availableWidth = proposal.width ?? .infinity
        var lineWidth: CGFloat = 0
        var lineHeight: CGFloat = 0
        var totalHeight: CGFloat = 0
        var widestLine: CGFloat = 0

        for subview in subviews {
            let itemSize = size(of: subview, availableWidth: availableWidth)
            if lineWidth > 0, lineWidth + spacing + itemSize.width > availableWidth {
                widestLine = max(widestLine, lineWidth)
                totalHeight += lineHeight + lineSpacing
                lineWidth = 0
                lineHeight = 0
            }
            lineWidth += (lineWidth > 0 ? spacing : 0) + itemSize.width
            lineHeight = max(lineHeight, itemSize.height)
        }

        widestLine = max(widestLine, lineWidth)
        return CGSize(
            width: availableWidth.isFinite ? availableWidth : widestLine,
            height: totalHeight + lineHeight
        )
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        let availableWidth = bounds.width
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let itemSize = size(of: subview, availableWidth: availableWidth)
            if x > bounds.minX, x + spacing + itemSize.width > bounds.maxX {
                x = bounds.minX
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            if x > bounds.minX { x += spacing }
            subview.place(
                at: CGPoint(x: x, y: y),
                proposal: ProposedViewSize(width: itemSize.width, height: itemSize.height)
            )
            x += itemSize.width
            lineHeight = max(lineHeight, itemSize.height)
        }
    }
}

/// Equal-width choices measured in the current language. Prefer one line,
/// then balance the rows (five media kinds become 3 + 2 instead of 4 + 1).
struct BalancedChoiceLayout: Layout {
    let spacing: CGFloat

    static func columns(count: Int, itemWidth: CGFloat, available: CGFloat, spacing: CGFloat) -> Int {
        guard count > 0, itemWidth > 0 else { return 1 }
        let total = CGFloat(count) * itemWidth + CGFloat(count - 1) * spacing
        guard available < total else { return count }
        let capacity = max(1, Int((max(0, available) + spacing) / (itemWidth + spacing)))
        let rows = (count + capacity - 1) / capacity
        return (count + rows - 1) / rows
    }

    private func metrics(width: CGFloat?, subviews: Subviews) -> (columns: Int, cell: CGSize) {
        let ideal = subviews.map { $0.sizeThatFits(.unspecified).width }.max() ?? 0
        let columns = Self.columns(count: subviews.count, itemWidth: ideal, available: width ?? .infinity, spacing: spacing)
        let gaps = CGFloat(columns - 1) * spacing
        let cellWidth: CGFloat
        if let width, width.isFinite {
            cellWidth = max(0, (width - gaps) / CGFloat(columns))
        } else {
            cellWidth = ideal
        }
        let proposal = ProposedViewSize(width: cellWidth, height: nil)
        let height = subviews.map { $0.sizeThatFits(proposal).height }.max() ?? 0
        return (columns, CGSize(width: cellWidth, height: height))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard !subviews.isEmpty else { return .zero }
        let (columns, cell) = metrics(width: proposal.width, subviews: subviews)
        let rows = (subviews.count + columns - 1) / columns
        return CGSize(
            width: CGFloat(columns) * (cell.width + spacing) - spacing,
            height: CGFloat(rows) * (cell.height + spacing) - spacing
        )
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (columns, cell) = metrics(width: bounds.width, subviews: subviews)
        for (index, subview) in subviews.enumerated() {
            let x = bounds.minX + CGFloat(index % columns) * (cell.width + spacing)
            let y = bounds.minY + CGFloat(index / columns) * (cell.height + spacing)
            subview.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: ProposedViewSize(cell))
        }
    }
}
