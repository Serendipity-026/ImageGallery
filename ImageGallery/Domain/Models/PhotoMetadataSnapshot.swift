//
//  PhotoMetadataSnapshot.swift
//  ImageGallery
//
//  A window cache must not retain the complete SwiftData metadata graph.
//  This value carries only the fields used by rendering, filtering and search.
//

import Foundation

nonisolated struct PhotoMetadataSnapshot: Equatable, Sendable {
    let photoID: UUID
    let capturedAt: Date
    let captureDateSource: PhotoCaptureDateSource?
    let camera: String?
    let lens: String?
    let focalLengthMM: Double?
    let apertureFNumber: Double?
    let exposureSeconds: Double?
    let iso: Int?
    let originalDateTimeText: String?

    init(
        photoID: UUID,
        capturedAt: Date,
        captureDateSource: PhotoCaptureDateSource? = nil,
        camera: String? = nil,
        lens: String? = nil,
        focalLengthMM: Double? = nil,
        apertureFNumber: Double? = nil,
        exposureSeconds: Double? = nil,
        iso: Int? = nil,
        originalDateTimeText: String? = nil
    ) {
        self.photoID = photoID
        self.capturedAt = capturedAt
        self.captureDateSource = captureDateSource
        self.camera = camera
        self.lens = lens
        self.focalLengthMM = focalLengthMM
        self.apertureFNumber = apertureFNumber
        self.exposureSeconds = exposureSeconds
        self.iso = iso
        self.originalDateTimeText = originalDateTimeText
    }

    init(metadata: PhotoMetadata) {
        self.init(
            photoID: metadata.photoID,
            capturedAt: metadata.capturedAt,
            captureDateSource: metadata.captureDateSource,
            camera: metadata.camera,
            lens: metadata.lens,
            focalLengthMM: metadata.focalLengthMM,
            apertureFNumber: metadata.apertureFNumber,
            exposureSeconds: metadata.exposureSeconds,
            iso: metadata.iso,
            originalDateTimeText: metadata.originalDateTimeText
        )
    }

    var hasEXIFSummary: Bool {
        camera != nil || lens != nil || focalLengthMM != nil || apertureFNumber != nil
            || exposureSeconds != nil || iso != nil || originalDateTimeText != nil
    }

    var formattedFocalLength: String? {
        guard let focalLengthMM else { return nil }
        return focalLengthMM.rounded() == focalLengthMM
            ? "\(Int(focalLengthMM))mm"
            : String(format: "%.1fmm", focalLengthMM)
    }

    var formattedAperture: String? {
        guard let apertureFNumber else { return nil }
        return apertureFNumber.rounded() == apertureFNumber
            ? "f/\(Int(apertureFNumber))"
            : String(format: "f/%.1f", apertureFNumber)
    }

    var formattedShutterSpeed: String? {
        guard let exposureSeconds, exposureSeconds > 0 else { return nil }
        if exposureSeconds >= 1 {
            return exposureSeconds.rounded() == exposureSeconds
                ? "\(Int(exposureSeconds))\""
                : String(format: "%.1f\"", exposureSeconds)
        }
        return "1/\(Int((1 / exposureSeconds).rounded()))s"
    }

    var searchableText: String {
        var components = [camera, lens, originalDateTimeText].compactMap { $0 }
        if let iso { components.append(String(iso)) }
        let date = Calendar(identifier: .gregorian).dateComponents(
            in: .gmt,
            from: capturedAt
        )
        if let year = date.year, let month = date.month, let day = date.day {
            components.append(String(format: "%04d-%02d-%02d", year, month, day))
        }
        return components.joined(separator: " ")
    }
}

nonisolated struct PhotoAlbumMembershipSnapshot: Equatable, Sendable {
    let photoID: UUID
    let albumID: UUID

    init(membership: PhotoAlbumMembership) {
        photoID = membership.photoID
        albumID = membership.albumID
    }
}
