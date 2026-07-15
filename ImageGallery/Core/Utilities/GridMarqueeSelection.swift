import CoreGraphics
import Foundation

/// Maps an Option-drag rectangle in the photo grid to the photo IDs it covers.
/// Keeping this geometry separate from the SwiftUI gesture makes the selection
/// semantics deterministic and easy to regress-test.
enum GridMarqueeSelection {
    static func selectedIDs(
        itemIDs: [UUID],
        rectangle: CGRect,
        columnCount: Int,
        cellSize: CGFloat,
        spacing: CGFloat,
        showsFilename: Bool
    ) -> Set<UUID> {
        guard !rectangle.isEmpty, columnCount > 0, cellSize > 0 else { return [] }

        let filenameHeight: CGFloat = showsFilename ? 20 : 0
        let rowHeight = cellSize + filenameHeight
        let horizontalStride = cellSize + spacing
        let verticalStride = rowHeight + spacing

        return Set(itemIDs.enumerated().compactMap { index, id in
            let row = index / columnCount
            let column = index % columnCount
            let cell = CGRect(
                x: CGFloat(column) * horizontalStride,
                y: CGFloat(row) * verticalStride,
                width: cellSize,
                height: rowHeight
            )
            return rectangle.intersects(cell) ? id : nil
        })
    }
}
