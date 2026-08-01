//
//  ContentLifecycleResources.swift
//  ImageGallery
//
//  Non-observable runtime resources owned by one main window.
//

@MainActor
final class ContentLifecycleResources {
    var hasStartedUITestAutoImport = false
    var fileMonitor: PhotoLibraryFileMonitor?
    var fileAvailabilityTask: Task<Void, Never>?
    var toastDismissTask: Task<Void, Never>?

    func stopAll() {
        toastDismissTask?.cancel()
        toastDismissTask = nil
        fileAvailabilityTask?.cancel()
        fileAvailabilityTask = nil
        fileMonitor?.stop()
        fileMonitor = nil
    }
}
