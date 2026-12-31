import AppKit
import CryptoKit
import Foundation
import ImageIO
import SwiftData
import UniformTypeIdentifiers

/// Versioned, deterministic input for Phase 7 large-library profiling.
///
/// The fixture uses JPEGs or mixed samples in an isolated SwiftData store. It never
/// reads from, imports, or writes to the user's normal library.
nonisolated struct LargeLibraryFixtureConfiguration: Equatable, Sendable {
    static let schemaVersion = 2
    static let supportedPhotoCounts: Set<Int> = [100, 1_000, 10_000, 50_000]

    let photoCount: Int
    let seed: UInt64
    let folderCount: Int
    let tagCount: Int
    let includesExpiredTrash: Bool
    let mixedMedia: Bool
    static let mixedSources = [
        "apollo.jpg", "motion-4k-hevc.mp4", "artwork-tone.mp3", "pages.pdf", "guide.md",
        "apollo.jpg", "motion-1080p.mp4", "sample-audio.m4a", "pages.pdf", "guide.md"
    ]
    static let mixedExtensions = mixedSources.map { ($0 as NSString).pathExtension }
    let imageVariantCount: Int

    init(
        photoCount: Int,
        seed: UInt64 = 701,
        folderCount: Int = 32,
        tagCount: Int = 24,
        imageVariantCount: Int = 12,
        includesExpiredTrash: Bool = true,
        mixedMedia: Bool = false
    ) throws {
        guard Self.supportedPhotoCounts.contains(photoCount) else {
            throw LargeLibraryFixtureError.unsupportedPhotoCount(photoCount)
        }
        guard folderCount > 0, tagCount > 0, imageVariantCount > 0 else {
            throw LargeLibraryFixtureError.invalidConfiguration
        }
        self.mixedMedia = mixedMedia
        self.includesExpiredTrash = includesExpiredTrash
        self.photoCount = photoCount
        self.seed = seed
        self.folderCount = folderCount
        self.tagCount = tagCount
        self.imageVariantCount = mixedMedia ? Self.mixedExtensions.count : imageVariantCount
    }

    var profileID: String { (mixedMedia ? "mixed-" : "") + (includesExpiredTrash ? "" : "active-") + "np701-\(photoCount)-seed\(seed)-v\(Self.schemaVersion)" }
}

nonisolated struct LargeLibraryFixtureManifest: Codable, Equatable, Sendable {
    let schemaVersion: Int
    let profileID: String
    let seed: UInt64
    let photoCount: Int
    let folderCount: Int
    let tagCount: Int
    let imageVariantCount: Int
    let trashedCount: Int
    let duplicatePhotoCount: Int
    let taggedPhotoCount: Int
    let filedPhotoCount: Int
    let logicalDigest: String
}

nonisolated struct LargeLibraryPhotoSpecification: Equatable, Sendable {
    let id: UUID
    let filename: String
    let importedAt: Date
    let fileSize: Int64
    let width: Int
    let height: Int
    let rating: Int
    let note: String
    let folderIndex: Int?
    let tagIndices: [Int]
    let fileHash: String
    let sortOrder: Int
    let trashedAt: Date?
    let imageVariantIndex: Int
}

nonisolated enum LargeLibraryFixtureError: Error, LocalizedError {
    case unsupportedPhotoCount(Int)
    case invalidConfiguration
    case imageContextCreationFailed
    case imageDestinationCreationFailed
    case imageEncodingFailed
    case existingPhotos(Int)
    case verificationFailed(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedPhotoCount(let count):
            return "Unsupported performance fixture size: \(count). Expected 100, 1000, 10000 or 50000."
        case .invalidConfiguration:
            return "Performance fixture configuration values must be positive."
        case .imageContextCreationFailed:
            return "Unable to create the generated JPEG drawing context."
        case .imageDestinationCreationFailed:
            return "Unable to create the generated JPEG destination."
        case .imageEncodingFailed:
            return "Unable to encode the generated JPEG."
        case .existingPhotos(let count):
            return "The isolated performance store is not empty (\(count) photos)."
        case .verificationFailed(let reason):
            return "Performance fixture verification failed: \(reason)"
        }
    }
}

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

@MainActor
enum LargeLibraryFixtureBuilder {
    static func build(
        configuration: LargeLibraryFixtureConfiguration,
        root: URL,
        modelContainer: ModelContainer
    ) throws -> LargeLibraryFixtureManifest {
        let setupContext = ModelContext(modelContainer)
        var descriptor = FetchDescriptor<Photo>()
        descriptor.fetchLimit = 1
        let existingCount = try setupContext.fetchCount(descriptor)
        guard existingCount == 0 else { throw LargeLibraryFixtureError.existingPhotos(existingCount) }

        let originals = root.appendingPathComponent("Originals", isDirectory: true)
        let variants = root.appendingPathComponent("Variants", isDirectory: true)
        try FileManager.default.createDirectory(at: originals, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: variants, withIntermediateDirectories: true)
        let variantURLs = try configuration.mixedMedia
            ? mixedVariants(in: variants)
            : makeImageVariants(count: configuration.imageVariantCount, directory: variants)
        let byteCounts = try variantURLs.map { url in
            Int64(try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0)
        }

        for index in 0..<configuration.folderCount {
            let folder = Folder(name: String(format: "Phase 7 Album %02d", index), order: index)
            folder.id = LargeLibraryFixtureSpecification.folderID(seed: configuration.seed, index: index)
            folder.createdAt = Date(timeIntervalSince1970: 1_577_836_800 + TimeInterval(index))
            setupContext.insert(folder)
        }
        for index in 0..<configuration.tagCount {
            let tag = Tag(
                name: String(format: "Phase 7 Tag %02d", index),
                colorHex: TagColors.presets[index % TagColors.presets.count],
                order: index
            )
            tag.id = LargeLibraryFixtureSpecification.tagID(seed: configuration.seed, index: index)
            tag.createdAt = Date(timeIntervalSince1970: 1_577_836_800 + TimeInterval(index))
            setupContext.insert(tag)
        }
        try setupContext.save()

        var trashedCount = 0
        var duplicatePhotoCount = 0
        var taggedPhotoCount = 0
        var filedPhotoCount = 0

        let chunkSize = 500
        for chunkStart in stride(from: 0, to: configuration.photoCount, by: chunkSize) {
            let chunkEnd = min(chunkStart + chunkSize, configuration.photoCount)
            try autoreleasepool {
                let chunkContext = ModelContext(modelContainer)
                let folders = try chunkContext.fetch(
                    FetchDescriptor<Folder>(sortBy: [SortDescriptor(\Folder.order)])
                )
                let tags = try chunkContext.fetch(
                    FetchDescriptor<Tag>(sortBy: [SortDescriptor(\Tag.order)])
                )
                guard folders.count == configuration.folderCount,
                      tags.count == configuration.tagCount else {
                    throw LargeLibraryFixtureError.invalidConfiguration
                }

                for index in chunkStart..<chunkEnd {
                    let spec = LargeLibraryFixtureSpecification.photo(at: index, configuration: configuration)
                    let shard = originals.appendingPathComponent(String(format: "%03d", index / 1_000), isDirectory: true)
                    if index.isMultiple(of: 1_000) {
                        try FileManager.default.createDirectory(at: shard, withIntermediateDirectories: true)
                    }
                    let fileURL = shard.appendingPathComponent(spec.filename)
                    try FileManager.default.linkItem(at: variantURLs[spec.imageVariantIndex], to: fileURL)

                    let photo = Photo(
                        filename: spec.filename,
                        fileURL: fileURL,
                        fileSize: configuration.mixedMedia ? byteCounts[spec.imageVariantIndex] : spec.fileSize,
                        width: spec.width,
                        height: spec.height
                    )
                    photo.id = spec.id
                    photo.importedAt = spec.importedAt
                    photo.rating = spec.rating
                    photo.note = spec.note
                    photo.fileHash = spec.fileHash
                    photo.sortOrder = spec.sortOrder
                    photo.trashedAt = spec.trashedAt
                    if let folderIndex = spec.folderIndex {
                        let album = folders[folderIndex]
                        photo.folder = album
                        chunkContext.insert(
                            PhotoAlbumMembership(photoID: photo.id, albumID: album.id)
                        )
                        filedPhotoCount += 1
                    }
                    photo.tags = spec.tagIndices.map { tags[$0] }
                    if !spec.tagIndices.isEmpty { taggedPhotoCount += 1 }
                    if spec.trashedAt != nil { trashedCount += 1 }
                    if index % 50 < 2 { duplicatePhotoCount += 1 }
                    chunkContext.insert(photo)
                }
                try chunkContext.save()
            }
        }

        let manifest = LargeLibraryFixtureManifest(
            schemaVersion: LargeLibraryFixtureConfiguration.schemaVersion,
            profileID: configuration.profileID,
            seed: configuration.seed,
            photoCount: configuration.photoCount,
            folderCount: configuration.folderCount,
            tagCount: configuration.tagCount,
            imageVariantCount: configuration.imageVariantCount,
            trashedCount: trashedCount,
            duplicatePhotoCount: duplicatePhotoCount,
            taggedPhotoCount: taggedPhotoCount,
            filedPhotoCount: filedPhotoCount,
            logicalDigest: LargeLibraryFixtureSpecification.logicalDigest(configuration: configuration)
        )
        let manifestData = try JSONEncoder.phase7.encode(manifest)
        try manifestData.write(to: root.appendingPathComponent("manifest.json"), options: .atomic)
        return manifest
    }

    static func verify(
        configuration: LargeLibraryFixtureConfiguration,
        root: URL,
        modelContainer: ModelContainer
    ) throws -> LargeLibraryFixtureManifest {
        let manifestURL = root.appendingPathComponent("manifest.json")
        let manifest = try JSONDecoder().decode(
            LargeLibraryFixtureManifest.self,
            from: Data(contentsOf: manifestURL)
        )
        let context = ModelContext(modelContainer)
        let photoCount = try context.fetchCount(FetchDescriptor<Photo>())
        let trashedCount = try context.fetchCount(FetchDescriptor<Photo>(predicate: #Predicate { $0.trashedAt != nil }))
        let folderCount = try context.fetchCount(FetchDescriptor<Folder>())
        let tagCount = try context.fetchCount(FetchDescriptor<Tag>())
        let originals = root.appendingPathComponent("Originals", isDirectory: true)
        let originalCount = FileManager.default.enumerator(
            at: originals,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )?.reduce(into: 0) { count, value in
            guard let url = value as? URL,
                  (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else { return }
            count += 1
        } ?? 0
        let expectedDigest = LargeLibraryFixtureSpecification.logicalDigest(configuration: configuration)
        let checks: [(Bool, String)] = [
            (trashedCount == manifest.trashedCount, "trash count mismatch"),
            (manifest.profileID == configuration.profileID, "profile ID mismatch"),
            (manifest.logicalDigest == expectedDigest, "logical digest mismatch"),
            (photoCount == configuration.photoCount, "expected \(configuration.photoCount) photos, found \(photoCount)"),
            (folderCount == configuration.folderCount, "expected \(configuration.folderCount) folders, found \(folderCount)"),
            (tagCount == configuration.tagCount, "expected \(configuration.tagCount) tags, found \(tagCount)"),
            (originalCount == configuration.photoCount, "expected \(configuration.photoCount) originals, found \(originalCount)"),
        ]
        if let failure = checks.first(where: { !$0.0 }) {
            throw LargeLibraryFixtureError.verificationFailed(failure.1)
        }
        return manifest
    }

    private static func mixedVariants(in directory: URL) throws -> [URL] {
        let pdf = directory.appendingPathComponent("pages.pdf")
        var bounds = CGRect(x: 0, y: 0, width: 612, height: 792)
        guard let context = CGContext(pdf as CFURL, mediaBox: &bounds, nil) else {
            throw LargeLibraryFixtureError.imageDestinationCreationFailed
        }
        for page in 0..<12 {
            context.beginPDFPage(nil)
            for line in 0..<64 {
                context.setFillColor(gray: CGFloat(line % 5) / 8, alpha: 1)
                context.fill(CGRect(x: 40, y: 40 + 11 * line, width: 200 + (page + line) * 37 % 300, height: 5))
            }
            context.endPDFPage()
        }
        context.closePDF()
        return LargeLibraryFixtureConfiguration.mixedSources.map { directory.appendingPathComponent($0) }
    }

    private static func makeImageVariants(count: Int, directory: URL) throws -> [URL] {
        try (0..<count).map { index in
            let url = directory.appendingPathComponent(String(format: "variant-%02d.jpg", index))
            let width = 1_920
            let height = 1_080
            guard let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { throw LargeLibraryFixtureError.imageContextCreationFailed }
            let hue = CGFloat(index) / CGFloat(max(1, count))
            context.setFillColor(NSColor(calibratedHue: hue, saturation: 0.55, brightness: 0.72, alpha: 1).cgColor)
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
            context.setFillColor(NSColor(calibratedHue: 1 - hue, saturation: 0.70, brightness: 0.95, alpha: 1).cgColor)
            context.fill(CGRect(x: 120 + index * 7, y: 140, width: 1_100, height: 520))
            context.setFillColor(NSColor.white.withAlphaComponent(0.72).cgColor)
            context.fillEllipse(in: CGRect(x: 980, y: 280 + index * 3, width: 620, height: 620))
            guard let image = context.makeImage(),
                  let destination = CGImageDestinationCreateWithURL(
                    url as CFURL,
                    UTType.jpeg.identifier as CFString,
                    1,
                    nil
                  ) else { throw LargeLibraryFixtureError.imageDestinationCreationFailed }
            CGImageDestinationAddImage(
                destination,
                image,
                [kCGImageDestinationLossyCompressionQuality: 0.82] as CFDictionary
            )
            guard CGImageDestinationFinalize(destination) else {
                throw LargeLibraryFixtureError.imageEncodingFailed
            }
            return url
        }
    }
}

private extension JSONEncoder {
    static var phase7: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return encoder
    }
}
