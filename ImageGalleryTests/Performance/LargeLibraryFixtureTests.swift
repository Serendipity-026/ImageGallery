import Foundation
import Testing
@testable import ImageGallery

@Suite("Phase 7 large-library fixture")
struct LargeLibraryFixtureTests {
    @Test("only source-of-truth profile sizes are accepted")
    func supportedSizes() throws {
        #expect(try LargeLibraryFixtureConfiguration(photoCount: 100).photoCount == 100)
        #expect(try LargeLibraryFixtureConfiguration(photoCount: 1_000).photoCount == 1_000)
        #expect(try LargeLibraryFixtureConfiguration(photoCount: 10_000).photoCount == 10_000)
        #expect(try LargeLibraryFixtureConfiguration(photoCount: 50_000).photoCount == 50_000)
        #expect(throws: LargeLibraryFixtureError.self) {
            try LargeLibraryFixtureConfiguration(photoCount: 1_001)
        }
    }

    @Test func activeStartupProfileHasNoExpiredRows() throws {
        let normal = try LargeLibraryFixtureConfiguration(photoCount: 100, includesExpiredTrash: false)
        let expired = try LargeLibraryFixtureConfiguration(photoCount: 100)
        #expect(normal.profileID != expired.profileID)
        #expect(LargeLibraryFixtureSpecification.logicalDigest(configuration: normal) !=
                LargeLibraryFixtureSpecification.logicalDigest(configuration: expired))
        for i in 0..<normal.photoCount {
            #expect(LargeLibraryFixtureSpecification.photo(at: i, configuration: normal).trashedAt == nil)
        }
    }

    @Test func mixedProfileInterleavesAllViewerKindsWithoutChangingJPEGProfile() throws {
        let mixed = try LargeLibraryFixtureConfiguration(photoCount: 100, includesExpiredTrash: false, mixedMedia: true)
        let photos = try LargeLibraryFixtureConfiguration(photoCount: 100, includesExpiredTrash: false)
        #expect(mixed.profileID != photos.profileID)
        #expect(LargeLibraryFixtureSpecification.logicalDigest(configuration: mixed) !=
                LargeLibraryFixtureSpecification.logicalDigest(configuration: photos))
        let extensions = (0..<100).map { index in
            let spec = LargeLibraryFixtureSpecification.photo(at: index, configuration: mixed)
            return URL(fileURLWithPath: spec.filename).pathExtension
        }
        #expect(Array(extensions.prefix(5)) == ["jpg", "mp4", "mp3", "pdf", "md"])
        #expect(Dictionary(grouping: extensions, by: { $0 }).mapValues { $0.count } ==
                ["jpg": 20, "mp4": 20, "mp3": 10, "m4a": 10, "pdf": 20, "md": 20])
        #expect(LargeLibraryFixtureSpecification.photo(at: 1, configuration: photos).filename == "phase7-00001.jpg")
    }

    @Test("same seed produces identical logical metadata")
    func deterministicMetadata() throws {
        let first = try LargeLibraryFixtureConfiguration(photoCount: 10_000, seed: 701)
        let second = try LargeLibraryFixtureConfiguration(photoCount: 10_000, seed: 701)
        let indices = [0, 1, 49, 50, 999, 9_999]

        #expect(indices.map { LargeLibraryFixtureSpecification.photo(at: $0, configuration: first) } ==
                indices.map { LargeLibraryFixtureSpecification.photo(at: $0, configuration: second) })
        #expect(LargeLibraryFixtureSpecification.logicalDigest(configuration: first) ==
                LargeLibraryFixtureSpecification.logicalDigest(configuration: second))
    }

    @Test("changing the seed changes identity and digest")
    func seedChangesDataset() throws {
        let first = try LargeLibraryFixtureConfiguration(photoCount: 10_000, seed: 701)
        let second = try LargeLibraryFixtureConfiguration(photoCount: 10_000, seed: 702)

        #expect(LargeLibraryFixtureSpecification.photo(at: 0, configuration: first).id !=
                LargeLibraryFixtureSpecification.photo(at: 0, configuration: second).id)
        #expect(LargeLibraryFixtureSpecification.logicalDigest(configuration: first) !=
                LargeLibraryFixtureSpecification.logicalDigest(configuration: second))
    }

    @Test("10k distribution remains representative and stable")
    func distributionContract() throws {
        let configuration = try LargeLibraryFixtureConfiguration(photoCount: 10_000, seed: 701)
        let photos = (0..<configuration.photoCount).map {
            LargeLibraryFixtureSpecification.photo(at: $0, configuration: configuration)
        }

        #expect(photos.count == 10_000)
        #expect(photos.filter { $0.trashedAt != nil }.count == 100)
        #expect(photos.filter { $0.folderIndex == nil }.count == 2_500)
        #expect(photos.filter { !$0.tagIndices.isEmpty }.count == 6_666)
        #expect(photos.filter { $0.fileHash.hasPrefix("duplicate-") }.count == 400)
        #expect(Set(photos.map(\.id)).count == photos.count)
        #expect(Set(photos.map(\.filename)).count == photos.count)
    }
}
