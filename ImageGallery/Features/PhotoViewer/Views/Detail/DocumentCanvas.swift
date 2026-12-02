//
//  DocumentCanvas.swift
//  ImageGallery
//
//  The paper canvas of the document viewer: a page card centered on the same
//  dark canvas that presents photographs, with margins, a soft shadow, and a
//  subtle clipping radius. Quick Look still renders the page; this view only
//  frames it so a document reads as one page in the library, not as a file
//  filling the window.
//

import SwiftUI

struct DocumentCanvas: View {
    let url: URL
    var photoID: UUID? = nil

    var body: some View {
        DocumentPaperPage(aspect: DocumentPaperAspect.aspect(for: url), photoID: photoID) {
            DocumentPreviewView(url: url)
        }
    }
}