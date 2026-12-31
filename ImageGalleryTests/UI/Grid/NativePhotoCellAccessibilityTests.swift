import AppKit
import Foundation
import Testing
@testable import ImageGallery

@MainActor
struct NativePhotoCellAccessibilityTests {
    @Test func selectedFocusRingFitsThinContent() {
        for thickness in [1, 2, 4, 6, 7, 32, 240] {
            for size in [CGSize(width: thickness, height: 240), CGSize(width: 240, height: thickness)] {
                let frame = CGRect(origin: .zero, size: size)
                let inset = NativePhotoContentGeometry.focusInset(in: frame)
                let ring = frame.insetBy(dx: inset, dy: inset)
                #expect(frame.contains(ring))
                #expect(min(ring.width, ring.height) >= 1)
                if thickness >= 7 { #expect(inset == 3) }
            }
        }
    }

    @Test func mediaFallbackMatchesContent() {
        for (suffix, expected) in [("pdf", "doc.text"), ("webloc", "globe"), ("m4a", "waveform"),
                                   ("mov", "film"), ("jpg", "photo")] {
            #expect(IconNames.mediaPlaceholder(for: URL(fileURLWithPath: "/sample." + suffix)) == expected)
        }
    }

    @Test func metadataIncludesSelectionRatingColorDimensionsAndAvailability() {
        let metadata = NativePhotoCellAccessibilityMetadata(
            filename: "IMG_501.jpg",
            width: 4032,
            height: 3024,
            rating: 5,
            colorLabel: "red",
            isSelected: true,
            isKeyboardFocused: true,
            isUnavailable: true
        )

        #expect(metadata.label == "IMG_501.jpg")
        #expect(metadata.isSelected)
        #expect(metadata.value.contains(Copy.Accessibility.accessibilitySelected))
        #expect(metadata.value.contains(Copy.Navigation.ratingStars(5)))
        #expect(metadata.value.contains(PhotoColorLabelPresentation.name(for: "red")))
        #expect(metadata.value.contains(Copy.Accessibility.a11yPhotoKeyboardFocused))
        #expect(metadata.value.contains(Copy.Accessibility.a11yPhotoUnavailable))
        #expect(metadata.help.contains("4032 × 3024"))
        #expect(metadata.help.contains(Copy.Accessibility.a11yPhotoUnavailable))
        #expect(metadata.help.contains(Copy.Accessibility.a11yThumbnailCellHint))
    }

    @Test func mediaHintsMatchOpenActionWithoutImageDimensions() {
        for kind in [LibraryMediaKind.audio, .video, .document, .webLink] {
            let metadata = NativePhotoCellAccessibilityMetadata(
                filename: "media", width: 0, height: 0, rating: 0,
                colorLabel: nil, isSelected: false, isKeyboardFocused: false,
                isUnavailable: false, mediaKind: kind
            )
            #expect(!metadata.help.contains("0 × 0"))
            let external = String(localized: "mediaOpenExternalHint", defaultValue: "按下在默认应用中打开")
            let preview = String(localized: "mediaOpenPreviewHint", defaultValue: "按下打开预览")
            #expect(metadata.help.contains(preview) == (kind != .webLink))
            #expect(metadata.help.contains(external) == (kind == .webLink))
        }
    }

    @Test func metadataReportsNoColorLabelAfterClearing() {
        let metadata = NativePhotoCellAccessibilityMetadata(
            filename: "photo.jpg", width: 100, height: 100, rating: 0,
            colorLabel: nil, isSelected: false, isKeyboardFocused: false, isUnavailable: false
        )
        #expect(metadata.value.contains(PhotoColorLabelPresentation.name(for: nil)))
    }

    @Test func collectionItemUpdatesSelectionAndPerformsAccessibilityPress() {
        let photo = Photo(
            filename: "IMG_501.jpg",
            fileURL: URL(fileURLWithPath: "/tmp/IMG_501.jpg"),
            fileSize: 1,
            width: 1200,
            height: 800
        )
        var openedPhotoID: UUID?
        let item = NativePhotoCollectionItem()
        item.loadView()
        item.apply(
            photo: photo,
            configuration: .init(
                cornerRadius: 8,
                showFilename: true,
                showKindBadges: true,
                showImageKindBadges: false,
                thumbnailCacheQuality: .defaultValue,
                thumbnailRefreshToken: 0,
                isUnavailable: false,
                contextMenuActions: .disabled,
                onOpen: { openedPhotoID = $0.id },
                onRelink: { _ in }
            )
        )

        #expect(item.accessibilityLabel == photo.filename)
        #expect((item.accessibilityValue as? String)?.contains(Copy.Accessibility.accessibilityUnselected) == true)
        #expect(!item.isAccessibilitySelected)

        item.isSelected = true
        item.setKeyboardFocused(true)
        #expect(item.isAccessibilitySelected)
        #expect((item.accessibilityValue as? String)?.contains(Copy.Accessibility.accessibilitySelected) == true)
        #expect((item.accessibilityValue as? String)?.contains(Copy.Accessibility.a11yPhotoKeyboardFocused) == true)
        #expect(item.accessibilityPerformPress())
        #expect(openedPhotoID == photo.id)
    }

    @Test func visualStateKeepsSelectionFocusAndAvailabilityIndependent() {
        let selected = NativePhotoCellVisualState(
            isSelected: true,
            isKeyboardFocused: false,
            isUnavailable: false
        )
        #expect(selected.selectionBorderWidth == 2)
        #expect(selected.focusTreatment == .none)
        #expect(selected.imageAlpha == 1)

        let combined = NativePhotoCellVisualState(
            isSelected: true,
            isKeyboardFocused: true,
            isUnavailable: true
        )
        #expect(combined.selectionBorderWidth == 2)
        #expect(combined.focusTreatment == .selectedInnerContrastRing)
        #expect(combined.showsUnavailableBadge)
        #expect(combined.imageAlpha < 1)

        let focusOnly = NativePhotoCellVisualState(
            isSelected: false,
            isKeyboardFocused: true,
            isUnavailable: false
        )
        #expect(focusOnly.selectionBorderWidth == 0)
        #expect(focusOnly.focusTreatment == .systemOuterRing)

        let increasedContrast = NativePhotoCellVisualState(
            isSelected: true,
            isKeyboardFocused: true,
            isUnavailable: false,
            prefersIncreasedContrast: true
        )
        #expect(increasedContrast.selectionBorderWidth > selected.selectionBorderWidth)
        #expect(increasedContrast.focusBorderWidth > combined.focusBorderWidth)
    }

    @Test func semanticStateColorsResolveInLightDarkAndHighContrastAppearances() throws {
        let appearances: [NSAppearance.Name] = [
            .aqua,
            .darkAqua,
            .accessibilityHighContrastAqua,
            .accessibilityHighContrastDarkAqua,
        ]

        for name in appearances {
            let appearance = try #require(NSAppearance(named: name))
            appearance.performAsCurrentDrawingAppearance {
                let colors = [
                    NSColor.controlAccentColor,
                    NSColor.keyboardFocusIndicatorColor,
                    NSColor.selectedControlTextColor,
                    NSColor.systemOrange,
                ]
                for color in colors {
                    let resolved = color.usingColorSpace(.deviceRGB)
                    #expect(resolved != nil)
                    #expect((resolved?.alphaComponent ?? 0) > 0)
                }
            }
        }
    }

}
