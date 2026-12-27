//
//  DocumentPaperAspect.swift
//  ImageGallery
//
//  Resolves the page shape for a document URL. PDFs carry their own page
//  bounds; other formats fall back to the shape of their default template.
//

import Foundation
import PDFKit

nonisolated enum DocumentPaperAspect {
    static func aspect(for url: URL) -> CGFloat {
        if url.pathExtension.lowercased() == "pdf",
           let document = PDFDocument(url: url),
           let page = document.page(at: 0) {
            let bounds = page.bounds(for: .mediaBox)
            if bounds.width > 0, bounds.height > 0 {
                return page.rotation % 180 == 0 ? bounds.width / bounds.height : bounds.height / bounds.width
            }
        }
        return DocumentPageMetrics.paperAspect(forExtension: url.pathExtension)
    }
}
