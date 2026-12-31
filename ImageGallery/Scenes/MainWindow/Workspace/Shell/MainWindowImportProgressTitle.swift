import AppKit
import SwiftUI

private struct MainWindowImportProgressTitleModifier: ViewModifier {
    let progress: ImportProgress?
    let baseTitle: String

    func body(content: Content) -> some View {
        content
            .onChange(of: progress) { _, newProgress in
                updateWindowTitle(for: newProgress)
            }
            .onChange(of: baseTitle, initial: true) { _, _ in
                updateWindowTitle(for: progress)
            }
    }

    private func updateWindowTitle(for progress: ImportProgress?) {
        guard let window = NSApp.mainWindow else { return }
        window.title = Self.title(for: progress, baseTitle: baseTitle)
    }

    private static func title(for progress: ImportProgress?, baseTitle: String) -> String {
        guard let progress else { return baseTitle }
        guard progress.total > 0 else { return Copy.Feedback.importProgressIndeterminateTitle }

        let percent = Int(progress.fraction * 100)
        return Copy.Feedback.importProgressTitle(
            current: progress.current,
            total: progress.total,
            percent: percent
        )
    }
}

extension View {
    func mainWindowImportProgressTitle(_ progress: ImportProgress?, baseTitle: String) -> some View {
        modifier(MainWindowImportProgressTitleModifier(progress: progress, baseTitle: baseTitle))
    }
}
