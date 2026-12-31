import AppKit
import SwiftUI

/// Window-local scalar bookmarks. Never retain a document, view or selected text.
@MainActor @Observable
final class DocumentReadingSession {
    enum Action: Equatable {
        case larger, smaller, fit
        case scroll(Scroll)
    }

    enum Scroll: Equatable {
        case lineUp, lineDown, pageUp, pageDown, start, end

        static func key(_ code: UInt16, modifiers: NSEvent.ModifierFlags) -> Self? {
            let flags = modifiers.intersection([.shift, .command, .option, .control])
            if code == 49, flags == .shift { return .pageUp }
            guard flags.isEmpty else { return nil }
            switch code {
            case 126: return .lineUp
            case 125: return .lineDown
            case 116: return .pageUp
            case 49, 121: return .pageDown
            case 115: return .start
            case 119: return .end
            default: return nil
            }
        }

        // Leave some text in common between consecutive screens.
        func offset(from current: CGFloat, height: CGFloat, maximum: CGFloat) -> CGFloat {
            let page = max(1, height - min(48, height * 0.15))
            let target: CGFloat = switch self {
            case .lineUp: current - 40
            case .lineDown: current + 40
            case .pageUp: current - page
            case .pageDown: current + page
            case .start: 0
            case .end: maximum
            }
            return max(0, min(target, maximum))
        }
    }
    struct Request {
        let id = UUID()
        let url: URL
        let action: Action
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
