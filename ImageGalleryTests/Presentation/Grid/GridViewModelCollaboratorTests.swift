//
//  GridViewModelCollaboratorTests.swift
//  ImageGalleryTests
//
//  Focused checks for the objects GridViewModel delegates to: scroll-anchor
//  publication, search presentation debounce, thumbnail refresh tokens and the
//  batch export session.
//

import Testing
import Foundation
@testable import ImageGallery

@MainActor
@Suite(.serialized)
struct GridViewModelCollaboratorTests {

    // MARK: - GridScrollAnchorTracker

    @Test func explicitAnchorPersistsAndClearsPendingScroll() {
        var persisted: [String?] = []
        let tracker = GridScrollAnchorTracker { persisted.append($0) }
        let scrolled = UUID()
        tracker.recordScroll(scrolled)
        #expect(tracker.pendingAnchor == scrolled.uuidString)
        #expect(tracker.publishedAnchor == nil)
        #expect(tracker.resolvedAnchor == scrolled.uuidString)

        let explicit = UUID()
        tracker.setAnchor(explicit.uuidString)
        #expect(tracker.pendingAnchor == nil)
        #expect(tracker.publishedAnchor == explicit.uuidString)
        #expect(tracker.resolvedAnchor == explicit.uuidString)
        #expect(persisted == [explicit.uuidString])

        // A stale publication after an explicit change is a no-op.
        tracker.publishPendingAnchor()
        #expect(tracker.publishedAnchor == explicit.uuidString)
        #expect(persisted == [explicit.uuidString])
    }

    @Test func publishingPromotesLatestPendingScroll() {
        var persisted: [String?] = []
        let tracker = GridScrollAnchorTracker { persisted.append($0) }
        tracker.recordScroll(UUID())
        let last = UUID()
        tracker.recordScroll(last)
        #expect(tracker.pendingAnchor == last.uuidString)

        tracker.publishPendingAnchor()
        #expect(tracker.publishedAnchor == last.uuidString)
        #expect(tracker.pendingAnchor == nil)
        #expect(persisted == [last.uuidString])
    }

    @Test func liveScrollPublishesAfterDebounce() async throws {
        var persisted: [String?] = []
        let tracker = GridScrollAnchorTracker { persisted.append($0) }
        let target = UUID()
        tracker.recordScroll(target)
        #expect(tracker.publishedAnchor == nil)
        #expect(persisted.isEmpty)

        try await Task.sleep(for: .milliseconds(300))
        #expect(tracker.publishedAnchor == target.uuidString)
        #expect(persisted == [target.uuidString])
    }

    // MARK: - GridSearchPresentationCoordinator

    @Test func blankQueryPresentsImmediately() {
        let coordinator = GridSearchPresentationCoordinator()
        coordinator.schedulePresentation(of: "   ") { _ in true }
        #expect(coordinator.presentedText == "   ")
    }

    @Test func nonBlankQueryWaitsForPauseAndLatestQueryWins() async throws {
        let coordinator = GridSearchPresentationCoordinator()
        coordinator.schedulePresentation(of: "ca") { _ in true }
        coordinator.schedulePresentation(of: "cat") { _ in true }
        #expect(coordinator.presentedText.isEmpty)

        try await Task.sleep(for: .milliseconds(300))
        #expect(coordinator.presentedText == "cat")
    }

    @Test func staleQueryIsNotAdopted() async throws {
        let coordinator = GridSearchPresentationCoordinator()
        coordinator.schedulePresentation(of: "cat") { _ in false }
        try await Task.sleep(for: .milliseconds(300))
        #expect(coordinator.presentedText.isEmpty)
    }

    @Test func immediatePresentationCancelsPendingDebounce() async throws {
        let coordinator = GridSearchPresentationCoordinator()
        coordinator.schedulePresentation(of: "cat") { _ in true }
        coordinator.presentImmediately("dog")
        #expect(coordinator.presentedText == "dog")

        try await Task.sleep(for: .milliseconds(300))
        #expect(coordinator.presentedText == "dog")
    }

    // MARK: - GridThumbnailRefreshTracker

    @Test func thumbnailRefreshTracksPerPhotoTokensAndRevision() {
        let tracker = GridThumbnailRefreshTracker()
        let first = UUID(), second = UUID()
        tracker.refresh(for: [first])
        #expect(tracker.tokens[first] == 1)
        #expect(tracker.tokens[second] == nil)
        #expect(tracker.revision == 1)

        tracker.refresh(for: [first, second])
        #expect(tracker.tokens[first] == 2)
        #expect(tracker.tokens[second] == 1)
        #expect(tracker.revision == 2)
    }

    // MARK: - GridExportSession

    @Test func batchExportDestinationAvoidsExistingFiles() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("GridExportSessionTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let occupied = directory.appendingPathComponent("photo.jpg")
        try Data().write(to: occupied)
        let unique = GridExportSession.uniqueDestinationForBatchExport(for: occupied)
        #expect(unique.lastPathComponent == "photo_1.jpg")

        try Data().write(to: unique)
        let next = GridExportSession.uniqueDestinationForBatchExport(for: occupied)
        #expect(next.lastPathComponent == "photo_2.jpg")
    }

    @Test func exportSessionStartsIdleAndCancelWithoutBatchIsNoOp() {
        let session = GridExportSession()
        #expect(!session.isRunning)
        #expect(session.progress == nil)

        session.cancel()
        #expect(!session.isRunning)
        #expect(session.progress == nil)
    }

    // MARK: - View model forwarding

    @Test func viewModelForwardsSearchPresentationThroughCollaborator() {
        let settings = UserSettings(defaults: FakeUserDefaults())
        let grid = GridViewModel(settings: settings, undoManager: ImageGalleryUndoManager())

        grid.setSearchTextImmediately("sunset")

        #expect(grid.searchText == "sunset")
        #expect(grid.presentedSearchText == "sunset")
    }
}
