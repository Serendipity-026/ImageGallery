#if DEBUG
import Foundation

extension ImageGalleryApp {
    /// Isolated, opt-in fixtures for exercising the real confirmation sheets.
    @MainActor func installDialogTestFixtures() {
        guard AppRuntimeEnvironment.isUITesting(), !didInstallDialogTestFixtures else { return }
        didInstallDialogTestFixtures = true
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-uitest-dialog-layout") || arguments.contains("-uitest-form-dialog-layout") {
            showDialogLayoutTestFixture = true
        }
        if arguments.contains("-uitest-shortcuts-dialog") {
            showShortcutsSheet = true
        }
        if arguments.contains("-uitest-web-image-dialogs") {
            for host in ["first.example.com", "second.example.com"] {
                guard let url = URL(string: "https://\(host)/image.png"),
                      let request = WebImageImportRequest(imageURL: url) else { continue }
                webImportQueue.enqueue(WebImageImportBatch(requests: [request]))
            }
        }
        if arguments.contains("-uitest-web-page-dialog"),
           let url = URL(string: "https://example.com/page"),
           let request = WebPageImportRequest(pageURL: url, title: "Test page", coverURL: nil) {
            webImportQueue.enqueue(request)
        }
    }
}
#endif
