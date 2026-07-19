//
//  SettingsControlAvailabilityTests.swift
//  ImageGalleryTests
//

import Testing
@testable import ImageGallery

@MainActor
struct SettingsControlAvailabilityTests {
    @Test func thumbnailControlsAreEnabledOnlyForGridRenderer() {
        #expect(SettingsControlAvailability.gridThumbnailControlsEnabled(for: .grid))
        #expect(!SettingsControlAvailability.gridThumbnailControlsEnabled(for: .list))
        #expect(!SettingsControlAvailability.gridThumbnailControlsEnabled(for: .timeline))
    }
}
