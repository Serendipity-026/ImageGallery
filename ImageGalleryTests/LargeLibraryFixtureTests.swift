import Foundation
import Testing
@testable import ImageGallery

@Suite("Phase 7 large-library fixture")
struct LargeLibraryFixtureTests {
    @Test("only source-of-truth profile sizes are accepted")
    func supportedSizes() throws {
        #expect(try LargeLibraryFixtureConfiguration(photoCount: 10_000).photoCount == 10_000)
        #expect(try LargeLibraryFixtureConfiguration(photoCount: 50_000).photoCount == 50_000)
        #expect(throws: LargeLibraryFixtureError.self) {
            try LargeLibraryFixtureConfiguration(photoCount: 1_000)
        }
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
        #expect(photos.filter(\.isFavorite).count == 910)
        #expect(photos.contains { $0.rating == 5 && !$0.isFavorite })
        #expect(photos.contains { $0.rating == 0 && $0.isFavorite })
        #expect(Set(photos.map(\.id)).count == photos.count)
        #expect(Set(photos.map(\.filename)).count == photos.count)
    }
}
