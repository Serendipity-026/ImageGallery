import Foundation
import Testing
@testable import ImageGallery

struct LibraryMediaKindTests {
    @Test func classifiesCommonFileCandidates() {
        #expect(LibraryMediaKind.candidate(for: URL(fileURLWithPath: "/tmp/photo.JPG")) == .image)
        #expect(LibraryMediaKind.candidate(for: URL(fileURLWithPath: "/tmp/clip.mov")) == .video)
        #expect(LibraryMediaKind.candidate(for: URL(fileURLWithPath: "/tmp/sound.mp3")) == .audio)
        #expect(LibraryMediaKind.candidate(for: URL(fileURLWithPath: "/tmp/readme.txt")) == nil)
        #expect(LibraryMediaKind.candidate(for: URL(fileURLWithPath: "/tmp/no-extension")) == nil)
    }

    @Test func classifiesSupportedDocuments() {
        for ext in ["doc", "docx", "xls", "xlsx", "ppt", "pptx", "pdf", "md", "markdown"] {
            #expect(LibraryMediaKind.candidate(for: URL(fileURLWithPath: "/tmp/file.\(ext.uppercased())")) == .document)
        }
    }

    @Test func viewerPresentsImagesAndDocumentsButExcludesExternalMedia() {
        #expect(LibraryMediaKind.isRenderableInViewer(URL(fileURLWithPath: "/tmp/photo.heic")))
        #expect(LibraryMediaKind.isRenderableInViewer(URL(fileURLWithPath: "/tmp/scan.dng")))
        #expect(!LibraryMediaKind.isRenderableInViewer(URL(fileURLWithPath: "/tmp/clip.mov")))
        #expect(!LibraryMediaKind.isRenderableInViewer(URL(fileURLWithPath: "/tmp/sound.mp3")))
        // Documents open in the embedded Quick Look canvas of the same viewer.
        #expect(LibraryMediaKind.isRenderableInViewer(URL(fileURLWithPath: "/tmp/report.pdf")))
        #expect(LibraryMediaKind.isRenderableInViewer(URL(fileURLWithPath: "/tmp/notes.md")))
        // Unknown extensions stay visible: the image loader, not the name, decides.
        #expect(LibraryMediaKind.isRenderableInViewer(URL(fileURLWithPath: "/tmp/no-extension")))
    }

    @Test func onlyClassifiesHttpAndHttpsAsWebLinks() {
        #expect(LibraryMediaKind.candidate(for: URL(fileURLWithPath: "/tmp/page.WEBLOC")) == .webLink)
        #expect(!LibraryMediaKind.isRenderableInViewer(URL(fileURLWithPath: "/tmp/page.webloc")))
        #expect(LibraryMediaKind.candidate(for: URL(string: "https://example.com/picture.jpg")!) == .webLink)
        #expect(LibraryMediaKind.candidate(for: URL(string: "http://example.com/")!) == .webLink)
        #expect(LibraryMediaKind.candidate(for: URL(string: "mailto:hello@example.com")!) == nil)
        #expect(LibraryMediaKind.candidate(for: URL(string: "https:/missing-host")!) == nil)
    }
}
