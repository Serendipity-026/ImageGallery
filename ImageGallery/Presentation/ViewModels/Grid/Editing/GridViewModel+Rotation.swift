import Foundation

extension GridViewModel {
    /// Freeze this command's targets; file work and result-aware history are
    /// owned by the window's coordinator, shared by every rotation entry point.
    func rotateSelected(clockwise: Bool) {
        // Video, audio, and documents have no pixels; selecting only those is
        // not a rotation request, and a mixed selection rotates the images.
        let ids = selectedPhotosInVisible
            .filter { LibraryMediaKind.candidate(for: $0.fileURL) == .image }
            .map(\.id)
        guard !ids.isEmpty else {
            dependencies.actions.enqueueToast(Copy.Library.toastSelectRotateFirst, .info, .normal, nil)
            return
        }
        guard let context = dependencies.state.library.modelContext(),
              let storage = dependencies.services.photoStorage else { return }
        if ids.count >= 10 {
            dependencies.actions.enqueueToast(Copy.Library.toastRotatingProgress(ids.count), .info, .short, nil)
        }
        rotationCoordinator.enqueue(
            photoIDs: ids, clockwise: clockwise, context: context, undoManager: undoManager,
            storage: storage,
            didCommit: { [weak self] ids in
                self?.refreshThumbnails(for: ids)
                self?.invalidatePhotoData()
            },
            didFinish: { [weak self] outcome in
                guard let self else { return }
                let succeeded = outcome.rotatedCount
                let failed = outcome.requestedCount - succeeded
                let undo = succeeded > 0 ? self.undoManager.undoActionForCurrentEntry() : nil
                self.dependencies.actions.enqueueToast(
                    failed == 0 ? Copy.Library.toastRotated(succeeded) : Copy.Library.toastRotationIncomplete(succeeded, failed: failed),
                    failed == 0 ? .success : .warning,
                    failed == 0 ? .normal : .long,
                    undo
                )
            },
            didFailVersionSwitch: { [weak self] in
                self?.dependencies.actions.enqueueToast(Copy.Library.toastRotationHistoryFailed, .warning, .long, nil)
            }
        )
    }
}
