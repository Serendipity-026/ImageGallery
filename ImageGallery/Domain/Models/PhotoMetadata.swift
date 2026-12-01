//
//  PhotoMetadata.swift
//  ImageGallery
//
//  Persistent metadata truth source introduced by the V3 schema.
//  Kept in a separate entity so the released V1/V2 Photo table remains frozen.
//

import Foundation
import SwiftData

enum PhotoCaptureDateSource: String, Codable, CaseIterable, Sendable {
    case exifOriginal
    case fileCreation
    case importTime
    case legacyImportTime
    case userEdited
}

@Model  // swift6-mode-scan: ignore mainactor_inferred_unsafe SwiftData @Model macro implicit @MainActor
final class PhotoMetadata {
    // Capture-date sorting and range filters keep a real SQLite index.
    // Do not use SwiftData's Spotlight indexing attribute here; see Photo.swift
    // for the CI crash caused by asynchronous Spotlight import tracking.
    #Index<PhotoMetadata>([\.capturedAt])

    /// Stable foreign key to `Photo.id`. A relationship is intentionally not
    /// added because that would mutate the released Photo entity checksum.
    @Attribute(.unique) var photoID: UUID

    /// Effective date used by sorting, search, and Inspector.
    var capturedAt: Date
    var captureDateSourceRawValue: String

    /// Original file-system creation date, when available.
    var fileCreatedAt: Date?

    /// Original EXIF offset in minutes from UTC (for example +08:00 = 480).
    /// nil means the source contained no trustworthy offset.
    var originalTimeZoneOffsetMinutes: Int?

    /// Original EXIF wall-clock value before offset resolution. Preserving it
    /// makes later policy changes auditable without touching the original file.
    var originalDateTimeText: String?

    // Core EXIF summary. Numeric values remain sortable and independently
    // formattable instead of persisting presentation strings.
    var camera: String?
    var lens: String?
    var focalLengthMM: Double?
    var apertureFNumber: Double?
    var exposureSeconds: Double?
    var iso: Int?

    var updatedAt: Date

    init(
        photoID: UUID,
        capturedAt: Date,
        captureDateSource: PhotoCaptureDateSource,
        fileCreatedAt: Date? = nil,
        originalTimeZoneOffsetMinutes: Int? = nil,
        originalDateTimeText: String? = nil,
        camera: String? = nil,
        lens: String? = nil,
        focalLengthMM: Double? = nil,
        apertureFNumber: Double? = nil,
        exposureSeconds: Double? = nil,
        iso: Int? = nil,
        updatedAt: Date = .now
    ) {
        self.photoID = photoID
        self.capturedAt = capturedAt
        self.captureDateSourceRawValue = captureDateSource.rawValue
        self.fileCreatedAt = fileCreatedAt
        self.originalTimeZoneOffsetMinutes = originalTimeZoneOffsetMinutes
        self.originalDateTimeText = originalDateTimeText
        self.camera = camera
        self.lens = lens
        self.focalLengthMM = focalLengthMM
        self.apertureFNumber = apertureFNumber
        self.exposureSeconds = exposureSeconds
        self.iso = iso
        self.updatedAt = updatedAt
    }

    var captureDateSource: PhotoCaptureDateSource {
        get { PhotoCaptureDateSource(rawValue: captureDateSourceRawValue) ?? .legacyImportTime }
        set { captureDateSourceRawValue = newValue.rawValue }
    }

    var hasEXIFSummary: Bool {
        camera != nil || lens != nil || focalLengthMM != nil || apertureFNumber != nil
            || exposureSeconds != nil || iso != nil || originalDateTimeText != nil
    }

    var formattedFocalLength: String? {
        guard let value = focalLengthMM else { return nil }
        return value.rounded() == value ? "\(Int(value))mm" : String(format: "%.1fmm", value)
    }

    var formattedAperture: String? {
        guard let value = apertureFNumber else { return nil }
        return value.rounded() == value ? "f/\(Int(value))" : String(format: "f/%.1f", value)
    }

    var formattedShutterSpeed: String? {
        guard let value = exposureSeconds, value > 0 else { return nil }
        if value >= 1 {
            return value.rounded() == value ? "\(Int(value))\"" : String(format: "%.1f\"", value)
        }
        return "1/\(Int((1 / value).rounded()))s"
    }

    var formattedOriginalCaptureDate: String {
        guard let originalDateTimeText else { return "—" }
        let normalized = originalDateTimeText.replacingOccurrences(
            of: ":",
            with: "-",
            options: [],
            range: originalDateTimeText.startIndex..<originalDateTimeText.index(
                originalDateTimeText.startIndex,
                offsetBy: min(10, originalDateTimeText.count)
            )
        )
        guard let minutes = originalTimeZoneOffsetMinutes else { return normalized }
        let sign = minutes < 0 ? "-" : "+"
        let magnitude = abs(minutes)
        return String(format: "%@ %@%02d:%02d", normalized, sign, magnitude / 60, magnitude % 60)
    }

    /// Stable text index built once when the metadata query snapshot changes.
    /// Avoids allocating a DateFormatter for every photo on every keystroke.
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
