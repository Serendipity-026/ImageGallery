import Foundation
import Darwin
import XCTest
@testable import ImageGallery

nonisolated final class PlaybackFileMonitorTests: XCTestCase {
    private func fixture() throws -> URL {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("sample.mp4")
        try Data(repeating: 7, count: 128).write(to: file)
        return file
    }

    @MainActor func test_repeatedMonitorSessionsReleaseFileDescriptors() async throws {
        let file = try fixture()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        var target = stat()
        XCTAssertEqual(file.withUnsafeFileSystemRepresentation { stat($0, &target) }, 0)
        func countOpenDescriptors() -> Int {
            var matches = 0
            for descriptor in 0..<min(getdtablesize(), 4096) {
                var info = stat()
                if fstat(descriptor, &info) == 0,
                   info.st_dev == target.st_dev, info.st_ino == target.st_ino {
                    matches += 1
                }
            }
            return matches
        }
        let baseline = countOpenDescriptors()
        let probe = PhotoLibraryFileMonitor()
        try probe.start(file: file) {}
        XCTAssertGreaterThan(countOpenDescriptors(), baseline, "The probe must detect the actual file descriptor")
        probe.stop()
        for _ in 0..<100 {
            let monitor = PhotoLibraryFileMonitor()
            try monitor.start(file: file) {}
            monitor.stop()
        }
        for _ in 0..<40 {
            if countOpenDescriptors() == baseline { return }
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertEqual(countOpenDescriptors(), baseline, "Stopped monitors must release their file descriptors")
    }

    @MainActor func test_fileContentChangeTriggersMonitoring() async throws {
        let file = try fixture()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let initial = try XCTUnwrap(MediaPlaybackFileSignature.read(file))
        let changed = expectation(description: "file change observed")
        let monitor = PhotoLibraryFileMonitor()
        try monitor.start(file: file) {
            if MediaPlaybackFileSignature.read(file) != initial { changed.fulfill() }
        }
        defer { monitor.stop() }
        let handle = try FileHandle(forWritingTo: file)
        try handle.truncate(atOffset: 0)
        try handle.close()
        await fulfillment(of: [changed], timeout: 4)
    }

    @MainActor func test_unrelatedPermissionsDoNotChangePlaybackSignature() throws {
        let file = try fixture()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let initial = try XCTUnwrap(MediaPlaybackFileSignature.read(file))
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
        XCTAssertEqual(MediaPlaybackFileSignature.read(file), initial)
    }

    @MainActor func test_atomicReplacementChangesSignatureEvenWithSameSizeAndDate() async throws {
        let file = try fixture()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let modified = Date(timeIntervalSince1970: 1_700_000_000)
        try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: file.path)
        let initial = try XCTUnwrap(MediaPlaybackFileSignature.read(file))
        let changed = expectation(description: "replacement observed")
        let monitor = PhotoLibraryFileMonitor()
        try monitor.start(file: file) {
            if MediaPlaybackFileSignature.read(file) != initial { changed.fulfill() }
        }
        defer { monitor.stop() }
        try Data(repeating: 8, count: 128).write(to: file, options: .atomic)
        try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: file.path)
        XCTAssertNotEqual(MediaPlaybackFileSignature.read(file), initial)
        await fulfillment(of: [changed], timeout: 4)
    }

    @MainActor func test_stoppingMonitorCancelsPendingChange() async throws {
        let file = try fixture()
        defer { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) }
        let unexpected = expectation(description: "stopped monitor must not notify")
        unexpected.isInverted = true
        let monitor = PhotoLibraryFileMonitor()
        try monitor.start(file: file) { unexpected.fulfill() }
        let handle = try FileHandle(forWritingTo: file)
        try handle.truncate(atOffset: 0)
        try handle.close()
        // Let the filesystem event enter the debounce window before stopping.
        try await Task.sleep(for: .milliseconds(150))
        monitor.stop()
        await fulfillment(of: [unexpected], timeout: 1)
    }
}
