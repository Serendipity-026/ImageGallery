import Foundation
import Testing
@testable import ImageGallery

@Suite("Library instance lock", .serialized)
struct LibraryInstanceLockTests {
    private func temporaryBase() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("InstanceLock_" + UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test func rejectsTheFilesystemRootAndRelativePaths() throws {
        #expect(throws: LibraryInstanceLock.LockError.unavailable(EINVAL)) {
            _ = try LibraryInstanceLock.lockURL(for: URL(fileURLWithPath: "/"))
        }
        #expect(throws: LibraryInstanceLock.LockError.unavailable(EINVAL)) {
            _ = try LibraryInstanceLock.lockURL(for: URL(string: "https://example.com/library")!)
        }
    }

    @Test func markerLivesNextToTheLibraryRoot() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Lib", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        #expect(try LibraryInstanceLock.lockURL(for: root).path
            == base.appendingPathComponent(".Lib.ImageGallery.instance.lock").path)
    }

    @Test func secondAcquireFailsWhileTheLockIsHeldThenSucceedsAfterRelease() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let root = base.appendingPathComponent("Lib", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        do {
            let held = try LibraryInstanceLock.acquire(root: root)
            withExtendedLifetime(held) {
                do {
                    _ = try LibraryInstanceLock.acquire(root: root)
                    Issue.record("A second process-level lock must not be granted")
                } catch let error as LibraryInstanceLock.LockError {
                    #expect(error == .inUse)
                } catch {
                    Issue.record("Unexpected lock error type")
                }
            }
        }
        let released = try LibraryInstanceLock.acquire(root: root)
        withExtendedLifetime(released) {}
    }

    @Test func symlinkedRootSharesThePhysicalLibraryLock() throws {
        let base = try temporaryBase(); defer { try? FileManager.default.removeItem(at: base) }
        let real = base.appendingPathComponent("real", isDirectory: true)
        try FileManager.default.createDirectory(at: real, withIntermediateDirectories: true)
        let link = base.appendingPathComponent("link", isDirectory: true)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: real)
        let held = try LibraryInstanceLock.acquire(root: link)
        withExtendedLifetime(held) {
            do {
                _ = try LibraryInstanceLock.acquire(root: real)
                Issue.record("The physical root must collide with the logical root")
            } catch let error as LibraryInstanceLock.LockError {
                #expect(error == .inUse)
            } catch {
                Issue.record("Unexpected lock error type")
            }
        }
    }
}
