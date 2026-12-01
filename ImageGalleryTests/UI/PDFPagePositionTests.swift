import CoreGraphics
import Foundation
import PDFKit
import Testing
@testable import ImageGallery

struct PDFPagePositionTests {
    @Test func positionIsClampedToTheDocument() {
        #expect(PDFPagePosition(pageIndex: 0, pageCount: 6).currentPageNumber == 1)
        #expect(PDFPagePosition(pageIndex: 2, pageCount: 6).currentPageNumber == 3)
        #expect(PDFPagePosition(pageIndex: 5, pageCount: 6).currentPageNumber == 6)
        // A page change that arrives late, after a shorter document replaced
        // the previous one, must not report a page that does not exist.
        #expect(PDFPagePosition(pageIndex: 9, pageCount: 6).currentPageNumber == 6)
        #expect(PDFPagePosition(pageIndex: -1, pageCount: 6).currentPageNumber == 1)
    }

    @Test func emptyDocumentHasNoKnownPosition() {
        let position = PDFPagePosition(pageIndex: 2, pageCount: 0)
        #expect(!position.isKnown)
        #expect(position.pageCount == 0)
        #expect(position.pageIndex == 0)
        #expect(PDFPagePosition(pageIndex: 0, pageCount: -3).pageCount == 0)
    }

    @Test func multiPagePDFReportsItsPageCount() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("pdf-pages-\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: url) }
        var mediaBox = CGRect(x: 0, y: 0, width: 300, height: 500)
        let context = try #require(CGContext(url as CFURL, mediaBox: &mediaBox, nil))
        for _ in 0..<3 {
            context.beginPDFPage(nil)
            context.endPDFPage()
        }
        context.closePDF()

        let document = try #require(PDFDocument(url: url))
        #expect(document.pageCount == 3)
        let lastPage = PDFPagePosition(pageIndex: document.pageCount - 1, pageCount: document.pageCount)
        #expect(lastPage.isKnown)
        #expect(lastPage.currentPageNumber == 3)
    }

    @Test func unreadablePDFHasNoPosition() {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("pdf-pages-\(UUID().uuidString).pdf")
        defer { try? FileManager.default.removeItem(at: url) }
        #expect(PDFDocument(url: url) == nil)
        let position = PDFPagePosition(pageIndex: 0, pageCount: 0)
        #expect(!position.isKnown)
    }
}
