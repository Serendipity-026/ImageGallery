import SwiftUI
import CoreGraphics
import Foundation
import PDFKit
import AppKit
import Testing
@testable import ImageGallery

struct DocumentPaperAspectTests {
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
        #expect(MarkdownPaperLayout.pageBlockLimit < 60)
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
