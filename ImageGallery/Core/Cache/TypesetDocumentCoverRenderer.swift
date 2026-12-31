//
//  TypesetDocumentCoverRenderer.swift
//  ImageGallery
//
//  Extension point for document formats the app typesets itself (Markdown).
//  The viewer feature owns the SwiftUI page stack, so it installs its cover
//  renderer during app composition; Core only knows this hook.
//

import CoreGraphics
import Foundation

@MainActor
enum TypesetDocumentCoverRenderer {
    typealias Render = @MainActor (URL, CGFloat) async -> CGImage?

    /// Renders a typeset first page for `url`, or nil when unavailable.
    static var markdown: Render?

    /// Installs the Markdown page renderer supplied by the viewer feature.
    static func installMarkdown(_ render: @escaping Render) {
        markdown = render
    }
}
