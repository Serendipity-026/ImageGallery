import AppKit
import Foundation

enum PhotosFinderRevealAction {
    static func reveal(_ url: URL) {
        reveal([url])
    }

    static func reveal(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        NSWorkspace.shared.activateFileViewerSelecting(urls)
    }
}
