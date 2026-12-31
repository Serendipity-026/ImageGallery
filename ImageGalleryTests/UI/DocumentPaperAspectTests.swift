import SwiftUI
import CoreGraphics
import Foundation
import PDFKit
import AppKit
import Testing
@testable import ImageGallery

struct DocumentPaperAspectTests {
    @Test @MainActor func markdownSpacingUsesDocumentContext() throws {
        let blocks = MarkdownDocumentParser.parse("# 首页\n\n## 摘要\n\n正文\n\n## 第二节").blocks
        try #require(blocks.count == 4)
        #expect(MarkdownPaperLayout.headingSpace(before: 0, in: blocks) == 0)
        #expect(MarkdownPaperLayout.headingSpace(before: 1, in: blocks) == 0)
        #expect(MarkdownPaperLayout.headingSpace(before: 3, in: blocks) == Spacing.md)
        func width(_ source: String) throws -> CGFloat {
            let block = try #require(MarkdownDocumentParser.parse(source).blocks.first)
            guard case .list(let list) = block else { Issue.record("Expected list"); return 0 }
            return MarkdownPaperLayout.markerWidth(for: list)
        }
        let bullet = try width("- 正文")
        let task = try width("- [x] 已完成")
        let number = try width("99. 一\n100. 二")
        #expect(bullet < task)
        #expect(number >= 32)
    }

    @Test @MainActor func shortWindowsCropThePageInsteadOfShrinkingItsText() {
        let size = MarkdownPaperLayout.readingSize(in: CGSize(width: 690, height: 448))
        #expect(size.width == MarkdownPaperLayout.pageWidth)
        #expect(size.height == 368)
        let narrow = MarkdownPaperLayout.readingSize(in: CGSize(width: 420, height: 448))
        #expect(narrow.width == 396)
        #expect(narrow.height == 368)
        let wide = MarkdownPaperLayout.readingSize(in: CGSize(width: 1280, height: 871))
        #expect(abs(wide.width / wide.height - DocumentPageMetrics.portraitAspect) < 0.001)
    }

    @Test @MainActor func zoomTracksTheCenterBlockAndKeepsThePaperTop() throws {
        let viewport = MarkdownViewport()
        viewport.frames = [8: CGRect(x: 0, y: 120, width: 300, height: 50),
                           9: CGRect(x: 0, y: 184, width: 300, height: 40)]
        #expect(viewport.zoomAnchor(height: 400) == nil)
        viewport.scrollOffset = 500
        let anchor = try #require(viewport.zoomAnchor(height: 400))
        #expect(anchor.index == 9)
        #expect(abs(anchor.fraction * 360 - 184) < 0.01)
        viewport.frames = [12: CGRect(x: 0, y: -400, width: 300, height: 2000)]
        #expect(viewport.zoomAnchor(height: 400)?.fraction == 0.25)
    }

    @Test @MainActor func snapshotStartsAtTheFirstPartiallyVisibleBlock() {
        let viewport = MarkdownViewport()
        viewport.frames = [
            998: CGRect(x: 0, y: -100, width: 408, height: 72),
            999: CGRect(x: 0, y: -14, width: 408, height: 40),
            1000: CGRect(x: 0, y: 40, width: 408, height: 20)
        ]
        let first = viewport.firstVisible(height: 368)
        #expect(first.index == 999)
        #expect(first.offset == MarkdownPaperLayout.insets.top + 14)
        let blocks = Array(repeating: MarkdownBlock.paragraph("正文"), count: 1200)
        let end = MarkdownPaperLayout.snapshotEnd(blocks, from: first.index, height: 368)
        #expect(end > first.index + 10 && end < first.index + 20)
        let empty = Array(repeating: MarkdownBlock.paragraph(""), count: 100)
        #expect(MarkdownPaperLayout.snapshotEnd(empty, from: 0, height: 900) > 64)
    }

    @Test @MainActor func measuredReturnStopsAtTheViewportButAllowsMissingGeometry() {
        let blocks = Array(repeating: MarkdownBlock.paragraph("正文"), count: 12000)
        let first = 9000
        var frames = [first: CGRect(x: 0, y: -450, width: 300, height: 900)]
        func end() -> Int {
            MarkdownPaperLayout.snapshotEnd(blocks, from: first, height: 400, frames: frames)
        }
        #expect(end() == first + 1)
        frames[first]?.size.height = 600
        frames[first + 2] = CGRect(x: 0, y: 382, width: 300, height: 36)
        #expect(end() > first + 3)
        frames[first + 1] = CGRect(x: 0, y: 164, width: 300, height: 204)
        #expect(end() == first + 3)
        frames[first + 1]?.size.height = 225
        #expect(end() == first + 2)
    }

    @Test @MainActor func returnImageUsesTheScrolledSliceWithoutChangingTheCover() throws {
        let document = MarkdownDocumentParser.parse("""
        | First column | Second column | Third column | Fourth column |
        |---|---|---|---|
        | Left | Middle | More | Right |
        """)
        let viewport = MarkdownViewport()
        func pixels(_ snapshot: MarkdownViewport?) throws -> Data {
            let image = ImageRenderer(content: MarkdownThumbnailPage(
                document: document, height: 200, columnWidth: 180, snapshot: snapshot
            ).environment(\.colorScheme, .light))
            let cg = try #require(image.cgImage)
            // Compare visible pixels only. ImageRenderer may pad each scanline.
            let gray = try #require(CGContext(data: nil, width: cg.width, height: cg.height,
                bitsPerComponent: 8, bytesPerRow: cg.width, space: CGColorSpaceCreateDeviceGray(),
                bitmapInfo: CGImageAlphaInfo.none.rawValue))
            gray.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
            return Data(bytes: try #require(gray.data), count: cg.width * cg.height)
        }
        let cover = try pixels(nil)
        let initial = try pixels(viewport)
        viewport.horizontalOffsets[0] = 100
        let shifted = try pixels(viewport)
        let unchanged = try pixels(nil)
        // Ignore subpixel antialiasing noise. A column change must move
        // substantial ink, while the independent cover keeps the same text.
        func changedPixels(_ a: Data, _ b: Data) -> Int {
            zip(a, b).filter { abs(Int($0) - Int($1)) > 32 }.count
        }
        let moved = changedPixels(initial, shifted)
        let coverDrift = changedPixels(cover, unchanged)
        print("Markdown slice pixels=\(cover.count) moved=\(moved) coverDrift=\(coverDrift)")
        #expect(cover.count == unchanged.count)
        #expect(moved > 500)
        #expect(coverDrift < 25)
    }

    @Test @MainActor func wrappedTableRowsReserveTheirFullHeight() throws {
        let text = String(repeating: "说明文字", count: 12)
        let source = "| 分组 | 条目 | 含义 |\n|---|---|---|\n| 整理 | 最近 7 天 | \(text) |\n| 文档 | 全部 | \(text) |"
        let block = try #require(MarkdownDocumentParser.parse(source).blocks.first)
        guard case .table(let table) = block else { Issue.record("Expected a table"); return }
        let widths = MarkdownTableLayout.widths(for: table, available: 408)
        #expect(widths.reduce(0, +) + Spacing.lg * 2 <= 408)
        #expect(widths[2] > widths[0])
        let view = NSHostingView(rootView: MarkdownBlockView(block: block).frame(width: 408))
        #expect(view.fittingSize.height > 120)
    }

    @Test func pdfPagesUseTheirOwnMediaBox() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("paper-aspect-\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: url) }
        var mediaBox = CGRect(x: 0, y: 0, width: 300, height: 500)
        let context = try #require(CGContext(url as CFURL, mediaBox: &mediaBox, nil))
        context.beginPDFPage(nil)
        context.endPDFPage()
        context.closePDF()
        let aspect = DocumentPaperAspect.aspect(for: url)
        #expect(abs(aspect - 300.0 / 500.0) < 0.001)
    }

    @Test func rotatedPDFUsesSameMediaBoxForCoverAndPaper() throws {
        let data = NSMutableData()
        var bounds = CGRect(x: 0, y: 0, width: 300, height: 500)
        let consumer = try #require(CGDataConsumer(data: data))
        let context = try #require(CGContext(consumer: consumer, mediaBox: &bounds, nil))
        context.beginPDFPage(nil)
        context.fill(bounds.insetBy(dx: 30, dy: 30))
        context.endPDFPage()
        context.closePDF()
        let document = try #require(PDFDocument(data: data as Data))
        let page = try #require(document.page(at: 0))
        page.rotation = 90
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".pdf")
        defer { try? FileManager.default.removeItem(at: url) }
        try #require(document.write(to: url))
        let cover = try #require(DocumentThumbnailGenerator.pdfCover(at: url, longestEdge: 500))
        #expect(cover.width == 500)
        #expect(cover.height == 300)
        // At twice the native size the black inset still occupies 80% of
        // the page height. Centering an unscaled page leaves this point white.
        let large = try #require(DocumentThumbnailGenerator.pdfCover(at: url, longestEdge: 1000))
        let bitmap = NSBitmapImageRep(cgImage: large)
        let ink = try #require(bitmap.colorAt(x: 200, y: 300)?.usingColorSpace(.deviceRGB))
        #expect(ink.redComponent < 0.1)
        #expect(abs(DocumentPaperAspect.aspect(for: url) - 5.0 / 3) < 0.001)
    }

    @Test func nonPDFDocumentsUseTheTemplateShape() {
        let spreadsheet = FileManager.default.temporaryDirectory
            .appendingPathComponent("paper-aspect-\(UUID().uuidString).xlsx")
        defer { try? FileManager.default.removeItem(at: spreadsheet) }
        #expect(DocumentPaperAspect.aspect(for: spreadsheet) == DocumentPageMetrics.landscapeAspect)

        let slides = FileManager.default.temporaryDirectory
            .appendingPathComponent("paper-aspect-\(UUID().uuidString).pptx")
        defer { try? FileManager.default.removeItem(at: slides) }
        #expect(DocumentPaperAspect.aspect(for: slides) == DocumentPageMetrics.widescreenAspect)
    }

    @Test func unreadablePDFFallsBackToTheTemplateShape() {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("paper-aspect-\(UUID().uuidString).pdf")
        #expect(DocumentPaperAspect.aspect(for: url) == DocumentPageMetrics.portraitAspect)
    }
}
