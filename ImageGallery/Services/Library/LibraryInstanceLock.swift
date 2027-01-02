//
//  LibraryInstanceLock.swift
//  ImageGallery
//
//  Ensures one cooperating process owns a persistent library at a time.
//

import Darwin
import Foundation

/// One cooperating application process owns a persistent library at a time.
/// The marker lives outside the directory swapped by restore. Never unlink it:
/// an unlinked locked inode would allow a second process to lock a new inode.
nonisolated final class LibraryInstanceLock: Sendable {
    enum LockError: Error, Equatable {
        case inUse
        case unavailable(Int32)
    }

    private let descriptors: [Int32]

    private init(descriptors: [Int32]) { self.descriptors = descriptors }

    deinit { for descriptor in descriptors { Darwin.close(descriptor) } }

    static func lockURL(for root: URL) throws -> URL {
        guard root.isFileURL, root.path.hasPrefix("/"), root.path != "/",
            !root.lastPathComponent.isEmpty
        else { throw LockError.unavailable(EINVAL) }
        let resolved = root.resolvingSymlinksInPath()
        guard resolved.path != "/", resolved.lastPathComponent != "/" else {
            throw LockError.unavailable(EINVAL)
        }
        // Keep a logical-path marker too: replacing a symlink root with a
        // directory must not change the identity of the already-held lock.
        let parent = root.deletingLastPathComponent().resolvingSymlinksInPath().standardizedFileURL
        return parent.appendingPathComponent(".\(root.lastPathComponent).ImageGallery.instance.lock")
    }

    static func acquire(root: URL) throws -> LibraryInstanceLock {
        let logical = try lockURL(for: root)
        let physical = try lockURL(for: root.resolvingSymlinksInPath())
        let markers = Set([logical, physical]).sorted { $0.path < $1.path }
        var descriptors: [Int32] = []
        do {
            for marker in markers {
                if let descriptor = try acquireDescriptor(at: marker, alreadyOwned: descriptors) {
                    descriptors.append(descriptor)
                }
            }
            return LibraryInstanceLock(descriptors: descriptors)
        } catch {
            for descriptor in descriptors { Darwin.close(descriptor) }
            throw error
        }
    }

    private static func acquireDescriptor(at lock: URL, alreadyOwned: [Int32]) throws -> Int32? {
        try FileManager.default.createDirectory(at: lock.deletingLastPathComponent(), withIntermediateDirectories: true)
        let descriptor = openLockDescriptor(lock)
        guard descriptor >= 0 else { throw LockError.unavailable(errno) }
        var owned = false
        defer { if !owned { Darwin.close(descriptor) } }
        var opened = stat()
        guard fstat(descriptor, &opened) == 0 else { throw LockError.unavailable(errno) }
        guard opened.st_mode & S_IFMT == S_IFREG, opened.st_nlink == 1,
            opened.st_uid == getuid()
        else { throw LockError.unavailable(EINVAL) }
        for existing in alreadyOwned {
            var prior = stat()
            guard fstat(existing, &prior) == 0 else { throw LockError.unavailable(errno) }
            if prior.st_dev == opened.st_dev && prior.st_ino == opened.st_ino { return nil }
        }
        guard flock(descriptor, LOCK_EX | LOCK_NB) == 0 else {
            let code = errno
            if code == EWOULDBLOCK || code == EAGAIN { throw LockError.inUse }
            throw LockError.unavailable(code)
        }
        let named = onDiskStat(lock)
        guard named.result == 0, named.info.st_dev == opened.st_dev, named.info.st_ino == opened.st_ino,
            named.info.st_nlink == 1
        else { throw LockError.unavailable(EAGAIN) }
        owned = true
        return descriptor
    }

    private static func openLockDescriptor(_ lock: URL) -> Int32 {
        lock.withUnsafeFileSystemRepresentation { path in
            guard let path else { return Int32(-1) }
            return Darwin.open(path, O_RDWR | O_CREAT | O_NOFOLLOW | O_CLOEXEC | O_NONBLOCK, mode_t(0o600))
        }
    }

    private static func onDiskStat(_ lock: URL) -> (result: Int32, info: stat) {
        var info = stat()
        let result = lock.withUnsafeFileSystemRepresentation { path in
            guard let path else { return Int32(-1) }
            return lstat(path, &info)
        }
        return (result, info)
    }
}
