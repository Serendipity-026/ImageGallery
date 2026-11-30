import Foundation
import SwiftData
import Testing
@testable import ImageGallery

@MainActor
struct LibraryHealthServiceTests {
    private enum InjectedFailure: Error {
        case beforeSave
    }

    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(
            for: Schema(versionedSchema: ImageGalleryCurrentSchema.self),
            migrationPlan: ImageGalleryMigrationPlan.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
    }

    private func makeFixture(in context: ModelContext) throws -> (
        photo: Photo,
        orphanMetadata: PhotoMetadata,
        orphanMembership: PhotoAlbumMembership
    ) {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("np904-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let fileURL = root.appendingPathComponent("actual.jpg")
        try Data([0xFF, 0xD8, 0xFF]).write(to: fileURL)

        let photo = Photo(
            filename: "stale-name.jpg",
            fileURL: fileURL,
            fileSize: 3,
            width: 1,
            height: 1
        )
        photo.rating = 8
        let invalidMetadata = PhotoMetadata(
            photoID: photo.id,
            capturedAt: .now,
            captureDateSource: .importTime
        )
        invalidMetadata.captureDateSourceRawValue = "unknown-source"
        let orphanMetadata = PhotoMetadata(
            photoID: UUID(),
            capturedAt: .now,
            captureDateSource: .importTime
        )
        let orphanMembership = PhotoAlbumMembership(photoID: UUID(), albumID: UUID())
        context.insert(photo)
        context.insert(invalidMetadata)
        context.insert(orphanMetadata)
        context.insert(orphanMembership)
        try context.save()
        return (photo, orphanMetadata, orphanMembership)
    }

    @Test func scanReportsInconsistenciesWithoutMutatingLibrary() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let fixture = try makeFixture(in: context)
        let report = try await LibraryHealthService.scan(in: context)
        let kinds = Set(report.issues.map(\.kind))

        #expect(report.scannedPhotoCount == 1)
        #expect(kinds == [
            .filenameMismatch,
            .invalidRating,
            .orphanMetadata,
            .orphanAlbumMembership,
            .invalidCaptureDateSource
        ])
        #expect(fixture.photo.filename == "stale-name.jpg")
        #expect(fixture.photo.rating == 8)
        #expect(try context.fetchCount(FetchDescriptor<PhotoMetadata>()) == 2)
        #expect(try context.fetchCount(FetchDescriptor<PhotoAlbumMembership>()) == 1)
    }

    @Test func scanReportsMissingOriginalAsManualOnly() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let photo = Photo(
            filename: "missing.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/np904-\(UUID().uuidString)/missing.jpg"),
            fileSize: 1,
            width: 1,
            height: 1
        )
        context.insert(photo)
        try context.save()

        let report = try await LibraryHealthService.scan(in: context)

        #expect(report.issues == [
            LibraryHealthIssue(kind: .missingOriginal, count: 1, examples: ["missing.jpg"])
        ])
        #expect(report.repairableIssueCount == 0)
        #expect(!LibraryHealthIssueKind.missingOriginal.isRepairable)
    }

    @Test func repairFixesSafeIssuesAndRescanIsHealthy() async throws {
        let container = try makeContainer()
        let context = container.mainContext
        let fixture = try makeFixture(in: context)

        let result = try LibraryHealthService.repair(
            kinds: Set(LibraryHealthIssueKind.allCases),
            in: context
        )
        let report = try await LibraryHealthService.scan(in: context)

        #expect(result.repairedCount == 5)
        #expect(fixture.photo.filename == "actual.jpg")
        #expect(fixture.photo.rating == 5)
        #expect(try context.fetchCount(FetchDescriptor<PhotoMetadata>()) == 1)
        #expect(try context.fetchCount(FetchDescriptor<PhotoAlbumMembership>()) == 0)
        #expect(report.issues.isEmpty)
    }

    @Test func repairRollsBackEveryChangeWhenSaveBoundaryFails() throws {
        let container = try makeContainer()
        let context = container.mainContext
        _ = try makeFixture(in: context)

        #expect(throws: InjectedFailure.beforeSave) {
            try LibraryHealthService.repair(
                kinds: Set(LibraryHealthIssueKind.allCases),
                in: context,
                beforeSave: { throw InjectedFailure.beforeSave }
            )
        }

        let photo = try #require(context.fetch(FetchDescriptor<Photo>()).first)
        #expect(photo.filename == "stale-name.jpg")
        #expect(photo.rating == 8)
        #expect(try context.fetchCount(FetchDescriptor<PhotoMetadata>()) == 2)
        #expect(try context.fetchCount(FetchDescriptor<PhotoAlbumMembership>()) == 1)
    }
}
