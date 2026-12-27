import SwiftUI

/// Window-local scalar bookmarks. Never retain a document, view or selected text.
@MainActor @Observable
final class DocumentReadingSession {
    enum Zoom { case larger, smaller, fit }
    struct Request {
        let id = UUID()
        let url: URL
        let action: Zoom
    }
    struct TextLocation {
        let block: Int
        let zoom: CGFloat
        let revision: MarkdownDocumentStore.Revision
        let anchor: CGFloat
        let offset: CGFloat
        let width: CGFloat
    }

    enum Bookmark {
        case markdown(TextLocation)
        case pdf(page: Int, point: CGPoint, scale: CGFloat?)
    }

    var request: Request?
    @ObservationIgnored private var bookmarks: [(URL, Bookmark)] = []

    func bookmark(for url: URL) -> Bookmark? {
        bookmarks.first { $0.0 == url }?.1
    }

    func remember(_ bookmark: Bookmark?, for url: URL) {
        bookmarks.removeAll { $0.0 == url }
        guard let bookmark else { return }
        bookmarks.append((url, bookmark))
        if bookmarks.count > 64 { bookmarks.removeFirst() }
    }

    static func supports(_ url: URL) -> Bool {
        ["pdf", "md", "markdown"].contains(url.pathExtension.lowercased())
    }
}
