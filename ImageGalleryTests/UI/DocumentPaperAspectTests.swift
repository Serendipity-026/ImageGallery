import CoreGraphics
import Foundation
import Testing
@testable import ImageGallery

struct DocumentPaperAspectTests {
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
