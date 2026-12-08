import AppKit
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

    @Test @MainActor func queuedReportsFromThePreviousDocumentAreDiscarded() async throws {
        let first = try makePDF(pageCount: 1)
        let second = try makePDF(pageCount: 3)
        defer {
            try? FileManager.default.removeItem(at: first)
            try? FileManager.default.removeItem(at: second)
        }

        var reports: [PDFPagePosition] = []
        let coordinator = PDFDocumentView.Coordinator { reports.append($0) }
        let view = PDFView(frame: NSRect(x: 0, y: 0, width: 400, height: 600))
        coordinator.attach(to: view)
        defer { coordinator.detach() }

        // Both loads happen before queued main-actor reports can run.
        coordinator.load(first, in: view)
        coordinator.load(second, in: view)
        for _ in 0..<10 { await Task.yield() }

        #expect(!reports.isEmpty)
        #expect(reports.allSatisfy { $0.pageCount == 3 })
    }

    @Test @MainActor func queuedReportsAreDiscardedAfterReaderIsDetached() async throws {
        let url = try makePDF(pageCount: 1)
        defer { try? FileManager.default.removeItem(at: url) }

        var reports: [PDFPagePosition] = []
        let coordinator = PDFDocumentView.Coordinator { reports.append($0) }
        let view = PDFView(frame: NSRect(x: 0, y: 0, width: 400, height: 600))
        coordinator.attach(to: view)
        coordinator.load(url, in: view)
        coordinator.detach()
        for _ in 0..<10 { await Task.yield() }

        #expect(reports.isEmpty)
    }

    private func makePDF(pageCount: Int) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("pdf-reports-\(UUID().uuidString).pdf")
        var mediaBox = CGRect(x: 0, y: 0, width: 300, height: 500)
        let context = try #require(CGContext(url as CFURL, mediaBox: &mediaBox, nil))
        for _ in 0..<pageCount {
            context.beginPDFPage(nil)
            context.endPDFPage()
        }
        context.closePDF()
        return url
    }
}
