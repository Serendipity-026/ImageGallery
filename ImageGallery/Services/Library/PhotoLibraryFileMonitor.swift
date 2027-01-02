//
//  PhotoLibraryFileMonitor.swift
//  ImageGallery
//
//  Watches the app-managed library directory and debounces filesystem events.
//  Events are advisory: callers always rescan before changing UI state.
//

import Darwin
import Foundation
import os

nonisolated final class PhotoLibraryFileMonitor: Sendable {
    private let queue = DispatchQueue(label: "com.imagegallery.photo-library-monitor", qos: .utility)
    // Sync discipline: all access to the source and debounce work is protected by state.
    private struct State: @unchecked Sendable {
        var source: DispatchSourceFileSystemObject?
        var pending: DispatchWorkItem?
        var generation: UInt64 = 0

        mutating func stop() {
            generation &+= 1
            pending?.cancel()
            pending = nil
            source?.cancel()
            source = nil
        }
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    func start(directory: URL, onChange: @escaping @Sendable () -> Void) throws {
        try start(url: directory, events: [.write, .delete, .rename, .revoke], onChange: onChange)
    }

    func start(file: URL, onChange: @escaping @Sendable () -> Void) throws {
        try start(url: file, events: [.write, .extend, .attrib, .delete, .rename, .revoke], onChange: onChange)
    }

    private func start(url: URL, events: DispatchSource.FileSystemEvent, onChange: @escaping @Sendable () -> Void)
        throws
    {
        let generation = state.withLock { state in
            state.stop()
            return state.generation
        }
        // Opening a volume can block. Keep it outside the lock so stop and
        // replacement never wait on a slow filesystem or the event queue.
        let descriptor = open(url.path, O_EVTONLY)
        guard descriptor >= 0 else {
            throw CocoaError(.fileNoSuchFile, userInfo: [NSFilePathErrorKey: url.path])
        }
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: descriptor, eventMask: events, queue: queue
        )
        source.setCancelHandler { close(descriptor) }
        source.setEventHandler { [weak self] in
            guard let self else { return }
            state.withLock { state in
                guard state.generation == generation else { return }
                let work = DispatchWorkItem(block: onChange)
                state.pending?.cancel()
                state.pending = work
                self.queue.asyncAfter(deadline: .now() + .milliseconds(350), execute: work)
            }
        }
        state.withLock { state in
            if state.generation == generation {
                state.source = source
            } else {
                source.cancel()
            }
            source.resume()
        }
    }

    func stop() {
        state.withLock { $0.stop() }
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
