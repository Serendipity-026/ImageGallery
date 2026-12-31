//
//  NativePhotoGridGeometry.swift
//  ImageGallery
//
//  Grid metrics, column policy and content geometry shared by the collection
//  layout, cells and badges.
//

import AppKit

/// Keeps the visual grid density stable while a split-view sidebar animates.
/// A user-selected thumbnail size chooses the column count once. Subsequent
/// width changes resize the cells inside that count instead of allowing the
/// flow layout to drop or add a whole column at any threshold.
nonisolated enum NativePhotoGridMetrics {
    static var sectionInset: NSEdgeInsets {
        let margin = PhotosChromeRhythm.workspaceInset
        return NSEdgeInsets(top: 14, left: margin, bottom: 14, right: margin)
    }

    /// A preserved column count may be correct while the sidebar animates,
    /// but it must not turn a grid into one enormous cell after a user grows
    /// the window. This leaves a little visual breathing room before a
    /// re-balance and then returns to the selected density.
    static let maximumPreferredCellExpansion: CGFloat = 1.25

    /// Returns the resize-only emergency floor that preserves the target
    /// column count across the entire supported sidebar-width range.
    ///
    /// The target count is resolved at the smallest detail width with the
    /// widest sidebar removed. We then calculate how narrow those same cells
    /// become when that sidebar is restored. A normal sidebar transition may
    /// compress cells down to this floor. The window's content minimum keeps
    /// the supported viewport usable, so resize operations never change count.
    static func emergencyMinimumCellWidth(
        preferredCellWidth: CGFloat,
        spacing: CGFloat,
        horizontalInsets: CGFloat,
        minimumDetailWidth: CGFloat,
        maximumSidebarWidth: CGFloat
    ) -> CGFloat {
        guard preferredCellWidth.isFinite,
              spacing.isFinite,
              horizontalInsets.isFinite,
              minimumDetailWidth.isFinite,
              maximumSidebarWidth.isFinite,
              preferredCellWidth > 0,
              spacing >= 0,
              minimumDetailWidth > horizontalInsets,
              maximumSidebarWidth >= 0 else {
            return 1
        }

        let sidebarHiddenUsableWidth = minimumDetailWidth
            + maximumSidebarWidth
            - horizontalInsets
        let targetColumnCount = max(
            1,
            Int((sidebarHiddenUsableWidth + spacing) / (preferredCellWidth + spacing))
        )
        let sidebarShownUsableWidth = minimumDetailWidth - horizontalInsets
        let compressedCellWidth = (
            sidebarShownUsableWidth - CGFloat(targetColumnCount - 1) * spacing
        ) / CGFloat(targetColumnCount)
        return max(1, floor(compressedCellWidth))
    }
}

nonisolated struct NativePhotoGridColumnPolicy: Equatable, Sendable {
    private(set) var columnCount: Int?

    mutating func reset() {
        columnCount = nil
    }

    mutating func resolve(
        availableWidth: CGFloat,
        preferredCellWidth: CGFloat,
        minimumCellWidth: CGFloat,
        spacing: CGFloat,
        horizontalInsets: CGFloat
    ) -> (columnCount: Int, cellWidth: CGFloat)? {
        let usableWidth = availableWidth - horizontalInsets
        guard usableWidth > 0,
              minimumCellWidth.isFinite,
              minimumCellWidth > 0 else { return nil }

        if columnCount == nil {
            columnCount = max(1, Int((usableWidth + spacing) / (preferredCellWidth + spacing)))
        }

        // Once resolved, only an explicit thumbnail zoom request may mutate
        // the count. Sidebar and window resizing redistribute the available
        // width across the same columns.
        let count = columnCount ?? 1
        // Preserve fractional movement as the sidebar animates. A tiny margin
        // prevents accumulated floating-point error at the trailing edge.
        let fittedWidth = cellWidth(
            for: count,
            usableWidth: usableWidth,
            spacing: spacing
        ) - 0.001
        return (count, max(1, fittedWidth))
    }

    private func cellWidth(for count: Int, usableWidth: CGFloat, spacing: CGFloat) -> CGFloat {
        (usableWidth - CGFloat(count - 1) * spacing) / CGFloat(count)
    }
}

/// Window-scoped, non-persistent grid state. SwiftUI owns its lifetime so a
/// NavigationSplitView transition may recreate the AppKit layout without
/// silently choosing a new column count.

/// Geometry shared by the photo content, its selection ring and badges.
/// The collection item remains the interaction target; this rect describes
/// only the pixels that are visibly occupied by an aspect-fit photo.
nonisolated enum NativePhotoContentGeometry {
    /// Leave at least one point for the ring on panoramic or very thin images.
    static func focusInset(in frame: CGRect) -> CGFloat {
        min(3, max(0, (min(frame.width, frame.height) - 1) / 2))
    }

    static let ratingPitch: CGFloat = 18

    /// Keep both controls together even when a sidebar compresses the cell.
    static func controlFrames(in row: CGRect) -> (label: CGRect, rating: CGRect, compact: Bool) {
        let width = max(0, row.width)
        let label = min(ratingPitch, width / 2)
        let compact = width < label + 5 * ratingPitch
        let rating = compact ? min(46, width - label) : 5 * ratingPitch
        let gap = min(4, max(0, width - label - rating))
        let x = row.midX - (label + gap + rating) / 2
        return (
            CGRect(x: x, y: row.minY, width: label, height: row.height),
            CGRect(x: x + label + gap, y: row.minY, width: rating, height: row.height),
            compact
        )
    }

    static func metadataFrames(imageFrame: CGRect, showsRating: Bool) -> (rating: CGRect, filename: CGRect) {
        let rowHeight: CGFloat = 24
        let top = imageFrame.maxY + 3
        return (
            CGRect(x: imageFrame.minX, y: top, width: imageFrame.width, height: rowHeight),
            CGRect(x: imageFrame.minX, y: top + (showsRating ? rowHeight : 0),
                   width: imageFrame.width, height: 17)
        )
    }

    static func fittedRect(imageSize: CGSize, in bounds: CGRect) -> CGRect {
        guard imageSize.width.isFinite,
              imageSize.height.isFinite,
              imageSize.width > 0,
              imageSize.height > 0,
              bounds.width > 0,
              bounds.height > 0 else {
            return bounds
        }

        let scale = min(bounds.width / imageSize.width, bounds.height / imageSize.height)
        let width = imageSize.width * scale
        let height = imageSize.height * scale
        // In the flipped canvas, move landscape photos toward the rating row.
        // Even an ultra-wide panorama must still cover the canvas center.
        let offset = min(12, max(0, bounds.height - height) / 4, height / 4)
        return CGRect(
            x: bounds.midX - width / 2,
            y: bounds.midY - height / 2 + offset,
            width: width,
            height: height
        )
    }
}
