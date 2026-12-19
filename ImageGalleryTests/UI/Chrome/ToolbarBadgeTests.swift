import AppKit
import SwiftUI
import Testing
@testable import ImageGallery

@MainActor
struct ToolbarBadgeTests {
    @Test func countStaysInsideControlAndCapsAt99Plus() throws {
        let single = try bounds(for: 1)
        let double = try bounds(for: 99)
        let capped = try bounds(for: 100)
        #expect(try bounds(for: 0).isNull)
        #expect(single.width < double.width)
        #expect(double.width < capped.width)
        #expect(try bounds(for: 1000) == capped)
        for frame in [single, double, capped] {
            #expect(CGRect(x: 0, y: 0, width: 32, height: 32).contains(frame))
            #expect(frame.maxX == 31)
            #expect(frame.minY == 0)
        }
    }

    // Render beyond the hit cell so overflow is measured rather than clipped.
    private func bounds(for count: Int) throws -> CGRect {
        let view = Color.clear.frame(width: 16, height: 16)
            .toolbarCountBadge(count)
            .frame(width: 32, height: 32)
            .padding(8)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        let bitmap = NSBitmapImageRep(cgImage: try #require(renderer.cgImage))
        var rect = CGRect.null
        for y in 0..<bitmap.pixelsHigh {
            for x in 0..<bitmap.pixelsWide where (bitmap.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.5 {
                rect = rect.union(CGRect(x: CGFloat(x) / 2 - 8, y: CGFloat(y) / 2 - 8, width: 0.5, height: 0.5))
            }
        }
        return rect
    }
}
