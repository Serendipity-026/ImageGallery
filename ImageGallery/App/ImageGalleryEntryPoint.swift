import SwiftUI

/// Dispatch before constructing SwiftUI/AppKit scenes or normal app storage.
@main
enum ImageGalleryEntryPoint {
    @MainActor static func main() {
        LibraryRestoreValidationProcess.runIfRequested()
        ImageGalleryApp.main()
    }
}
