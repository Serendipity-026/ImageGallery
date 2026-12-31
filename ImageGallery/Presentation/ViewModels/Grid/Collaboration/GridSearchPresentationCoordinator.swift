//
//  GridSearchPresentationCoordinator.swift
//  ImageGallery
//
//  Debounces the search field's typed query before the visible-photo
//  derivation adopts it. The text field stays immediate; only the query that
//  drives filtering lags behind, so large libraries keep the previous result
//  on screen while the next keystroke arrives.
//

import Foundation
import Observation

@MainActor
@Observable
final class GridSearchPresentationCoordinator {
    /// Query currently driving visible-photo derivation.
    private(set) var presentedText = ""
    @ObservationIgnored private var presentationTask: Task<Void, Never>?

    /// Pause after the last keystroke before a non-blank query is adopted.
    nonisolated static let presentationDelay: Duration = .milliseconds(140)

    /// Adopts a blank query immediately and waits for a pause before adopting
    /// a non-blank one. The latest scheduled query cancels the previous one.
    func schedulePresentation(
        of query: String,
        isStillCurrent: @escaping @MainActor (String) -> Bool
    ) {
        presentationTask?.cancel()
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            presentationTask = nil
            presentedText = query
            return
        }
        presentationTask = Task { [weak self] in
            do {
                try await Task.sleep(for: Self.presentationDelay)
            } catch {
                return
            }
            guard !Task.isCancelled, let self, isStillCurrent(query) else { return }
            self.presentedText = query
        }
    }

    /// Cancels any pending debounce and adopts the query right away.
    func presentImmediately(_ query: String) {
        presentationTask?.cancel()
        presentationTask = nil
        presentedText = query
    }
}
