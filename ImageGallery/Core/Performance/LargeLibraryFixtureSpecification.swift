//
//  LargeLibraryFixtureSpecification.swift
//  ImageGallery
//
//  Deterministic per-photo specification and digest for the large-library
//  fixture. Split from the builder so the recipe can be reviewed and tested
//  without creating a store.
//

import Foundation
import CryptoKit

nonisolated enum LargeLibraryFixtureSpecification {
    private static let epoch = Date(timeIntervalSince1970: 1_577_836_800) // 2020-01-01 UTC

    static func photo(
        at index: Int,
        configuration: LargeLibraryFixtureConfiguration
    ) -> LargeLibraryPhotoSpecification {
        precondition(index >= 0 && index < configuration.photoCount)
        let mixed = splitMix64(configuration.seed &+ UInt64(index))
        let shape = index % 3
        let dimensions: (Int, Int) = switch shape {
        case 0: (1_920, 1_080)
        case 1: (1_080, 1_620)
        default: (1_440, 1_440)
        }
        let isDuplicate = index % 50 < 2
        let duplicateGroup = index / 50
        let fileHash = isDuplicate
            ? String(format: "duplicate-%08d", duplicateGroup)
            : String(format: "unique-%016llx", mixed)
        let folderIndex = index.isMultiple(of: 4) ? nil : Int(mixed % UInt64(configuration.folderCount))
        let tagIndices: [Int]
        if index.isMultiple(of: 3) {
            tagIndices = []
        } else {
            let first = Int((mixed >> 8) % UInt64(configuration.tagCount))
            let second = Int((mixed >> 24) % UInt64(configuration.tagCount))
            tagIndices = first == second ? [first] : [first, second]
        }
        let importedAt = epoch.addingTimeInterval(TimeInterval(index * 61))
        let trashedAt = configuration.includesExpiredTrash && index.isMultiple(of: 100)
            ? importedAt.addingTimeInterval(86_400 * 30)
            : nil

        let formats = LargeLibraryFixtureConfiguration.mixedExtensions
        let ext = configuration.mixedMedia ? formats[index % formats.count] : "jpg"
        let size = configuration.mixedMedia ? (ext == "jpg" ? (500, 625) : (0, 0)) : dimensions
        return LargeLibraryPhotoSpecification(
            id: deterministicUUID(seed: configuration.seed, namespace: 1, index: index),
            filename: String(format: "phase7-%05d", index) + "." + ext,
            importedAt: importedAt,
            fileSize: Int64(180_000 + (mixed % 6_000_000)),
            width: size.0,
            height: size.1,
            rating: Int((mixed >> 40) % 6),
            note: index.isMultiple(of: 20) ? "Phase 7 deterministic fixture \(index)" : "",
            folderIndex: folderIndex,
            tagIndices: tagIndices,
            fileHash: fileHash,
            sortOrder: configuration.photoCount - index,
            trashedAt: trashedAt,
            imageVariantIndex: configuration.mixedMedia ? index % formats.count : Int(mixed % UInt64(configuration.imageVariantCount))
        )
    }

    static func folderID(seed: UInt64, index: Int) -> UUID {
        deterministicUUID(seed: seed, namespace: 2, index: index)
    }

    static func tagID(seed: UInt64, index: Int) -> UUID {
        deterministicUUID(seed: seed, namespace: 3, index: index)
    }

    static func logicalDigest(configuration: LargeLibraryFixtureConfiguration) -> String {
        var hasher = SHA256()
        update(&hasher, "schema=\(LargeLibraryFixtureConfiguration.schemaVersion);seed=\(configuration.seed);photos=\(configuration.photoCount);folders=\(configuration.folderCount);tags=\(configuration.tagCount);variants=\(configuration.imageVariantCount)\n")
        for index in 0..<configuration.photoCount {
            let item = photo(at: index, configuration: configuration)
            update(
                &hasher,
                "\(item.id.uuidString)|\(item.filename)|\(Int(item.importedAt.timeIntervalSince1970))|\(item.fileSize)|\(item.width)x\(item.height)|\(item.rating)|\(item.note)|\(item.folderIndex.map(String.init) ?? "-")|\(item.tagIndices.map(String.init).joined(separator: ","))|\(item.fileHash)|\(item.sortOrder)|\(item.trashedAt.map { String(Int($0.timeIntervalSince1970)) } ?? "-")|\(item.imageVariantIndex)\n"
            )
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    private static func update(_ hasher: inout SHA256, _ value: String) {
        hasher.update(data: Data(value.utf8))
    }

    private static func deterministicUUID(seed: UInt64, namespace: UInt64, index: Int) -> UUID {
        let upper = splitMix64(seed ^ (namespace &* 0x9E37_79B9_7F4A_7C15) ^ UInt64(index))
        let lower = splitMix64(upper ^ UInt64(index))
        var upperBigEndian = upper.bigEndian
        var lowerBigEndian = lower.bigEndian
        var bytes = withUnsafeBytes(of: &upperBigEndian) { Array($0) }
        bytes += withUnsafeBytes(of: &lowerBigEndian) { Array($0) }
        bytes[6] = (bytes[6] & 0x0F) | 0x40
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3],
            bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11],
            bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }

    private static func splitMix64(_ value: UInt64) -> UInt64 {
        var z = value &+ 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
