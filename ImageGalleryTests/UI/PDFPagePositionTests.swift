import AppKit
import CoreGraphics
import CoreText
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
        #expect(view.document == nil)
        for _ in 0..<10 { await Task.yield() }

        #expect(reports.isEmpty)
    }

    @Test @MainActor func snapshotGeometryChangesWhenThePDFZoomChanges() throws {
        let url = try makePDF(pageCount: 3)
        defer { try? FileManager.default.removeItem(at: url) }
        let view = PDFView(frame: CGRect(x: 0, y: 0, width: 420, height: 520))
        view.displayMode = .singlePageContinuous
        view.displayBox = .mediaBox
        view.document = PDFDocument(url: url)
        view.layoutDocumentView()
        let first = try #require(PDFViewport(view))
        #expect(first == PDFViewport(view))
        let result = try #require(first.render(document: CGPDFDocument(url as CFURL)))
        #expect(result.width <= 2048 && result.height <= 2048)

        // Headless CI runners may not republish visiblePages after an in-place
        // scale change until a draw pass. Lay out a fresh view at the zoomed
        // scale so the snapshot geometry is still compared deterministically.
        let zoomed = PDFView(frame: view.frame)
        zoomed.displayMode = .singlePageContinuous
        zoomed.displayBox = .mediaBox
        zoomed.document = PDFDocument(url: url)
        zoomed.scaleFactor = view.scaleFactor * 1.5
        zoomed.layoutDocumentView()
        let enlarged = try #require(PDFViewport(zoomed))
        #expect(first != enlarged)
        let clip = try #require(zoomed.documentView?.enclosingScrollView?.contentView)
        let visible = zoomed.convert(clip.bounds, from: clip).intersection(zoomed.bounds)
        #expect(enlarged.contentRect.size == visible.size)
        #expect(enlarged.contentRect.width <= enlarged.size.width)
        #expect(enlarged.contentRect.height <= enlarged.size.height)
    }

    @Test @MainActor func replacingPDFWithShorterFileDiscardsMissingDestination() async throws {
        let url = try makePDF(pageCount: 1)
        defer { try? FileManager.default.removeItem(at: url) }
        let session = DocumentReadingSession()
        session.remember(.pdf(page: 9, point: .zero, scale: 2), for: url)
        var latest: PDFPagePosition?
        let coordinator = PDFDocumentView.Coordinator { latest = $0 }
        coordinator.session = session
        let view = PDFView(frame: CGRect(x: 0, y: 0, width: 420, height: 520))
        coordinator.attach(to: view)
        defer { coordinator.detach() }
        coordinator.load(url, in: view)
        for _ in 0..<10 { await Task.yield() }
        #expect(session.bookmark(for: url) == nil)
        #expect(latest == PDFPagePosition(pageIndex: 0, pageCount: 1))
    }

    @Test @MainActor func rapidPageChangesPublishOnlyTheSettledPage() async throws {
        let url = try makePDF(pageCount: 24)
        defer { try? FileManager.default.removeItem(at: url) }
        let view = PDFView(frame: CGRect(x: 0, y: 0, width: 420, height: 520))
        PDFDocumentView.configure(view)
        var reports: [PDFPagePosition] = []
        let reader = PDFDocumentView.Coordinator { reports.append($0) }
        reader.attach(to: view)
        defer { reader.detach() }
        reader.load(url, in: view)
        view.layoutDocumentView()
        let document = try #require(view.document)
        for index in 1..<document.pageCount {
            view.go(to: try #require(document.page(at: index)))
            NotificationCenter.default.post(name: .PDFViewPageChanged, object: view)
        }
        for _ in 0..<10 { await Task.yield() }
        #expect(reports == [PDFPagePosition(pageIndex: 23, pageCount: 24)])
        NotificationCenter.default.post(name: .PDFViewPageChanged, object: view)
        for _ in 0..<10 { await Task.yield() }
        #expect(reports.count == 1)
    }

    @Test @MainActor func continuousZoomPreservesPagePoint() throws {
        let url = try makePDF(pageCount: 4)
        defer { try? FileManager.default.removeItem(at: url) }
        let view = PDFView(frame: CGRect(x: 0, y: 0, width: 450, height: 520))
        PDFDocumentView.configure(view)
        let reader = PDFDocumentView.Coordinator { _ in }
        reader.attach(to: view)
        defer { reader.detach() }
        reader.load(url, in: view)
        view.layoutDocumentView()
        #expect(view.displayMode == .singlePageContinuous)
        #expect(!view.pageShadowsEnabled)
        #expect(view.pageBreakMargins.top + view.pageBreakMargins.bottom == 12)
        let page = try #require(view.document?.page(at: 1))
        view.go(to: page)
        view.layoutSubtreeIfNeeded()
        let anchor = try #require(PDFReadingAnchor(view))
        #expect(anchor.page === page)
        let initial = view.scaleFactor
        for action in [DocumentReadingSession.Action.larger, .larger, .smaller, .fit] {
            reader.apply(.init(url: url, action: action), in: view)
            let current = try #require(PDFReadingAnchor(view))
            #expect(current.page === anchor.page)
            #expect(abs(current.point.y - anchor.point.y) < 2)
            #expect(abs(current.point.x - anchor.point.x) < 2)
            if action == .larger { #expect(view.scaleFactor > initial) }
        }
        #expect(view.autoScales)
    }

    @Test @MainActor func keyboardReadingPreservesPDFTextSelection() throws {
        let url = try makePDF(pageCount: 3, text: "Reading notes")
        defer { try? FileManager.default.removeItem(at: url) }
        let view = PDFView(frame: CGRect(x: 0, y: 0, width: 450, height: 520))
        PDFDocumentView.configure(view)
        let reader = PDFDocumentView.Coordinator { _ in }
        reader.attach(to: view)
        defer { reader.detach() }
        reader.load(url, in: view)
        view.layoutDocumentView()
        let page = try #require(view.document?.page(at: 0))
        let selection = try #require(page.selection(for: NSRange(location: 0, length: 7)))
        view.setCurrentSelection(selection, animate: false)
        for action in [DocumentReadingSession.Action.larger, .fit, .scroll(.end), .scroll(.start)] {
            reader.apply(.init(url: url, action: action), in: view)
            #expect(view.currentSelection?.string == "Reading")
        }
    }

    private func makePDF(pageCount: Int, text: String? = nil) throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("pdf-reports-\(UUID().uuidString).pdf")
        var mediaBox = CGRect(x: 0, y: 0, width: 300, height: 500)
        let context = try #require(CGContext(url as CFURL, mediaBox: &mediaBox, nil))
        for _ in 0..<pageCount {
            context.beginPDFPage(nil)
            if let text {
                let line = CTLineCreateWithAttributedString(NSAttributedString(string: text))
                context.textPosition = CGPoint(x: 30, y: 400)
                CTLineDraw(line, context)
            }
            context.endPDFPage()
        }
        context.closePDF()
        return url
    }
}

@MainActor
struct DocumentReadingSessionTests {
    @Test func readingKeysPreserveSelectionAndSystemCommands() {
        typealias Move = DocumentReadingSession.Scroll
        #expect(Move.key(49, modifiers: []) == .pageDown)
        #expect(Move.key(49, modifiers: .shift) == .pageUp)
        #expect(Move.key(125, modifiers: [.numericPad, .function]) == .lineDown)
        #expect(Move.key(126, modifiers: .shift) == nil)
        #expect(Move.key(49, modifiers: .command) == nil)
        #expect(Move.key(123, modifiers: []) == nil)
        #expect(Move.key(121, modifiers: .function) == .pageDown)
        #expect(Move.key(116, modifiers: .function) == .pageUp)
        #expect(Move.pageDown.offset(from: 0, height: 400, maximum: 600) == 352)
        #expect(Move.pageUp.offset(from: 352, height: 400, maximum: 600) == 0)
        #expect(Move.pageDown.offset(from: 550, height: 400, maximum: 600) == 600)
    }

    @Test func bookmarksAreWindowLocalBoundedAndReplaceable() {
        let session = DocumentReadingSession()
        let file = URL(fileURLWithPath: "/first.pdf")
        session.remember(.pdf(page: 34, point: .zero, scale: 1.3), for: file)
        #expect(DocumentReadingSession().bookmark(for: file) == nil)
        session.remember(.pdf(page: 12, point: .zero, scale: 1), for: file)
        guard case .pdf(12, _, 1) = session.bookmark(for: file) else {
            Issue.record("Wrong bookmark")
            return
        }
        for index in 0..<64 {
            session.remember(
                .pdf(page: index, point: .zero, scale: nil),
                for: URL(fileURLWithPath: "/\(index).pdf"))
        }
        #expect(session.bookmark(for: file) == nil)
    }

    @Test func linksOnlyLeaveTheReaderForWebOrEmail() throws {
        for value in ["https://example.com", "http://example.org", "mailto:a@example.org"] {
            let url = try #require(URL(string: value))
            #expect(MarkdownLink.canOpen(url))
        }
        for value in ["file:///private/file", "app:open", "javascript:void(0)", "#go", "relative.md"] {
            let url = try #require(URL(string: value))
            #expect(!MarkdownLink.canOpen(url))
        }
        let document = MarkdownDocumentParser.parse("[jump](#chapter-2)\n\n## Chapter 2\n\n## 说明")
        #expect(document.headingIndex(for: "chapter-2") == 1)
        #expect(document.headingIndex(for: "说明") == 2)
        #expect(document.headingIndex(for: "missing") == nil)
    }
}
