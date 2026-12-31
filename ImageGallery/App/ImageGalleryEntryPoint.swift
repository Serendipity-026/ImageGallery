import SwiftUI

/// Dispatch before constructing SwiftUI/AppKit scenes or normal app storage.
@main
enum ImageGalleryEntryPoint {
    @MainActor static func main() {
        // The viewer feature supplies the Markdown cover renderer; Core only
        // knows the registration hook.
        MarkdownPageThumbnailRenderer.installDocumentCoverRenderer()
        LibraryRestoreValidationProcess.runIfRequested()
        #if DEBUG
        if CommandLine.arguments.contains("--design-gallery") {
            DesignGalleryApp.main()
            return
        }
        #endif
        ImageGalleryApp.main()
    }
}
