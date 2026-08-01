import Foundation
import Testing
@testable import ImageGallery

struct PhotoMetadataResolverTests {
    private let importedAt = Date(timeIntervalSince1970: 1_700_000_000)
    private let fileCreatedAt = Date(timeIntervalSince1970: 1_600_000_000)

    @Test func exifOffsetProducesAbsoluteInstantAndPreservesOriginalZone() throws {
        let exif = PhotoEXIF(
            camera: "Canon EOS R5",
            lens: "RF 24-70mm",
            focalLengthMM: 70,
            apertureFNumber: 2.8,
            exposureSeconds: 0.005,
            isoValue: 400,
            originalDateTimeText: "2026:07:07 00:30:00",
            originalTimeZoneOffsetText: "+08:00"
        )
        let draft = PhotoMetadataResolver.resolve(
            exif: exif,
            fileCreatedAt: fileCreatedAt,
            importedAt: importedAt,
            preferredSource: .exif,
            readsEXIF: true
        )
        #expect(draft.captureDateSource == .exifOriginal)
        #expect(draft.originalTimeZoneOffsetMinutes == 480)
        #expect(draft.camera == "Canon EOS R5")
        #expect(draft.iso == 400)

        let formatter = ISO8601DateFormatter()
        #expect(formatter.string(from: draft.capturedAt) == "2026-07-06T16:30:00Z")
    }

    @Test func missingOffsetUsesDeterministicFloatingUTC() {
        let exif = PhotoEXIF(originalDateTimeText: "2026:07:07 00:30:00")
        let draft = PhotoMetadataResolver.resolve(
            exif: exif,
            fileCreatedAt: nil,
            importedAt: importedAt,
            preferredSource: .exif,
            readsEXIF: true
        )
        #expect(draft.originalTimeZoneOffsetMinutes == nil)
        #expect(ISO8601DateFormatter().string(from: draft.capturedAt) == "2026-07-07T00:30:00Z")
    }

    @Test func invalidExifFallsBackToFileCreationThenImportTime() {
        let invalid = PhotoEXIF(originalDateTimeText: "not-a-date")
        let fileFallback = PhotoMetadataResolver.resolve(
            exif: invalid,
            fileCreatedAt: fileCreatedAt,
            importedAt: importedAt,
            preferredSource: .exif,
            readsEXIF: true
        )
        #expect(fileFallback.capturedAt == fileCreatedAt)
        #expect(fileFallback.captureDateSource == .fileCreation)

        let importFallback = PhotoMetadataResolver.resolve(
            exif: invalid,
            fileCreatedAt: nil,
            importedAt: importedAt,
            preferredSource: .exif,
            readsEXIF: true
        )
        #expect(importFallback.capturedAt == importedAt)
        #expect(importFallback.captureDateSource == .importTime)
    }

    @Test(arguments: [
        "2026:02:30 12:00:00", "2026:13:01 12:00:00", "2026:01:01 25:00:00"
    ])
    func impossibleExifCalendarValuesFallBack(text: String) {
        let draft = PhotoMetadataResolver.resolve(
            exif: PhotoEXIF(originalDateTimeText: text),
            fileCreatedAt: fileCreatedAt,
            importedAt: importedAt,
            preferredSource: .exif,
            readsEXIF: true
        )
        #expect(draft.capturedAt == fileCreatedAt)
        #expect(draft.captureDateSource == .fileCreation)
    }

    @Test func explicitPreferencesOverrideExifWithoutDiscardingSummary() {
        let exif = PhotoEXIF(
            camera: "NIKON D850",
            originalDateTimeText: "2026:07:07 14:32:10",
            originalTimeZoneOffsetText: "+08:00"
        )
        let created = PhotoMetadataResolver.resolve(
            exif: exif,
            fileCreatedAt: fileCreatedAt,
            importedAt: importedAt,
            preferredSource: .createdAt,
            readsEXIF: true
        )
        #expect(created.captureDateSource == .fileCreation)
        #expect(created.camera == "NIKON D850")
        #expect(created.originalTimeZoneOffsetMinutes == 480)

        let imported = PhotoMetadataResolver.resolve(
            exif: exif,
            fileCreatedAt: fileCreatedAt,
            importedAt: importedAt,
            preferredSource: .importedAt,
            readsEXIF: true
        )
        #expect(imported.captureDateSource == .importTime)
        #expect(imported.capturedAt == importedAt)
    }

    @Test func disablingExifDoesNotPersistExifValues() {
        let exif = PhotoEXIF(
            camera: "Private Camera",
            originalDateTimeText: "2026:07:07 14:32:10",
            originalTimeZoneOffsetText: "+08:00"
        )
        let draft = PhotoMetadataResolver.resolve(
            exif: exif,
            fileCreatedAt: fileCreatedAt,
            importedAt: importedAt,
            preferredSource: .exif,
            readsEXIF: false
        )
        #expect(draft.captureDateSource == .fileCreation)
        #expect(draft.camera == nil)
        #expect(draft.originalDateTimeText == nil)
        #expect(draft.originalTimeZoneOffsetMinutes == nil)
    }

    @Test(arguments: [
        ("+00:00", 0), ("+08:00", 480), ("-05:30", -330), ("+14:00", 840)
    ])
    func parsesValidOffsets(text: String, minutes: Int) {
        #expect(PhotoMetadataResolver.parseOffsetMinutes(text) == minutes)
    }

    @Test(arguments: ["+14:01", "+24:00", "+08:60", "0800", "Z", ""])
    func rejectsInvalidOffsets(text: String) {
        #expect(PhotoMetadataResolver.parseOffsetMinutes(text) == nil)
    }
}
