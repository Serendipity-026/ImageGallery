//
//  PhotoLibraryFileMonitor.swift
//  ImageGallery
//
//  Watches the app-managed library directory and debounces filesystem events.
//  Events are advisory: callers always rescan before changing UI state.
//

import Foundation
import Darwin
import os

nonisolated final class PhotoLibraryFileMonitor {
    private let queue = DispatchQueue(label: "com.imagegallery.photo-library-monitor", qos: .utility)
    private var source: DispatchSourceFileSystemObject?
    private var pendingNotification: DispatchWorkItem?

    func start(directory: URL, onChange: @escaping @Sendable () -> Void) throws {
        try start(url: directory, events: [.write, .delete, .rename, .revoke], onChange: onChange)
    }

    func start(file: URL, onChange: @escaping @Sendable () -> Void) throws {
        try start(url: file, events: [.write, .extend, .attrib, .delete, .rename, .revoke], onChange: onChange)
    }

    private func start(url: URL, events: DispatchSource.FileSystemEvent, onChange: @escaping @Sendable () -> Void) throws {
        var startupError: Error?
        queue.sync {
            stopLocked()
            let descriptor = open(url.path, O_EVTONLY)
            guard descriptor >= 0 else {
                startupError = CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: url.path])
                return
            }

            let source = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: descriptor,
                eventMask: events,
                queue: queue
            )
            source.setEventHandler { [weak self] in
                guard let self else { return }
                self.pendingNotification?.cancel()
                let work = DispatchWorkItem(block: onChange)
                self.pendingNotification = work
                self.queue.asyncAfter(deadline: .now() + .milliseconds(350), execute: work)
            }
            source.setCancelHandler { close(descriptor) }
            self.source = source
            source.resume()
        }
        if let startupError { throw startupError }
    }

    func stop() {
        queue.sync { stopLocked() }
    }

    private func stopLocked() {
        pendingNotification?.cancel()
        pendingNotification = nil
        source?.cancel()
        source = nil
    }

    deinit {
        stop()
    }
}

nonisolated struct PhotoFileAvailability: Sendable, Equatable {
    nonisolated enum State: Sendable, Equatable {
        case available
        case unavailable
    }

    let photoID: UUID
    let state: State
}

enum PhotoFileAvailabilityScanner {
    /// Filesystem-only scan. Keeping this independent of SwiftData makes it
    /// safe to run off the main actor and straightforward to test.
    nonisolated static func scan(_ files: [(id: UUID, url: URL)]) -> [PhotoFileAvailability] {
        files.map { file in
            // `isReadableFile` already returns false for a missing path. Avoid
            // a separate existence query for every record during a large
            // library startup scan.
            let available = FileManager.default.isReadableFile(atPath: file.url.path)
            return PhotoFileAvailability(
                photoID: file.id,
                state: available ? .available : .unavailable
            )
        }
    }
}
