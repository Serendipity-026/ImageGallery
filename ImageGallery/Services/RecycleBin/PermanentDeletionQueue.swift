//
//  PermanentDeletionQueue.swift
//  ImageGallery
//

import Foundation

/// FIFO ownership for one live library container. Waiting does not block the
/// main thread; cancelled requests acquire and immediately release their turn.
/// The waiting service keeps its container alive, preventing identity reuse.
@MainActor
enum PermanentDeletionQueue {
    private static var waiters: [ObjectIdentifier: [CheckedContinuation<Void, Never>]] = [:]

    static func acquire(_ containerID: ObjectIdentifier) async {
        if waiters[containerID] == nil {
            waiters[containerID] = []
            return
        }
        await withCheckedContinuation { continuation in
            waiters[containerID, default: []].append(continuation)
        }
    }

    static func release(_ containerID: ObjectIdentifier) {
        guard var pending = waiters[containerID] else { return }
        if pending.isEmpty {
            waiters.removeValue(forKey: containerID)
        } else {
            let next = pending.removeFirst()
            waiters[containerID] = pending
            next.resume()
        }
    }
}
