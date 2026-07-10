import AppKit
import SwiftUI

private struct MainWindowImportProgressTitleModifier: ViewModifier {
    let progress: ImportProgress?

    func body(content: Content) -> some View {
        content
            .onChange(of: progress) { _, newProgress in
                updateWindowTitle(for: newProgress)
            }
    }

    private func updateWindowTitle(for progress: ImportProgress?) {
        guard let window = NSApp.mainWindow else { return }
        window.title = Self.title(for: progress)
    }

    private static func title(for progress: ImportProgress?) -> String {
        guard let progress else { return "ImageGallery" }
        guard progress.total > 0 else { return "ImageGallery — 导入中…" }

        let percent = Int(progress.fraction * 100)
        return "ImageGallery — 导入中 \(progress.current)/\(progress.total) (\(percent)%)"
    }
}

extension View {
    func mainWindowImportProgressTitle(_ progress: ImportProgress?) -> some View {
        modifier(MainWindowImportProgressTitleModifier(progress: progress))
    }
}
