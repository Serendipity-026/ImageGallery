import AppKit
import Testing
@testable import ImageGallery

@MainActor
struct PhotoColorLabelPresentationTests {
    @Test func labelsKeepMenuOrderAndUniqueIdentifiers() {
        #expect(PhotoColorLabelPresentation.labels.count == 8)
        #expect(PhotoColorLabelPresentation.labels.map(\.value) == [nil, "red", "orange", "yellow", "green", "blue", "pink", "purple"])
        #expect(Set(PhotoColorLabelPresentation.labels.map(\.id)).count == 8)
        #expect(PhotoColorLabelPresentation.name(for: "red") == PhotoColorLabelPresentation.labels[1].name)
        #expect(PhotoColorLabelPresentation.name(for: "unknown") == PhotoColorLabelPresentation.labels[0].name)
    }

    @Test func swatchesShareOneDrawingAtTwoSurfaceSizes() {
        let menuSwatch = PhotoColorLabelPresentation.swatch(for: "blue")
        let cellSwatch = PhotoColorLabelPresentation.swatch(for: "blue", dimension: 14, border: .secondaryLabelColor)
        #expect(menuSwatch.size == NSSize(width: 12, height: 12))
        #expect(cellSwatch.size == NSSize(width: 14, height: 14))
        #expect(!menuSwatch.isTemplate)
        #expect(!cellSwatch.isTemplate)
    }

    @Test func menuTitleCarriesSwatchAttachmentAndName() {
        let title = PhotoColorLabelPresentation.menuTitle(for: "green")
        let attachment = title.attribute(.attachment, at: 0, effectiveRange: nil) as? NSTextAttachment
        #expect(attachment != nil)
        // The attachment itself occupies U+FFFC, followed by the indented name.
        #expect(title.string.hasSuffix("  " + PhotoColorLabelPresentation.name(for: "green")))
    }

    @Test func appKitMenuReflectsSharedAndMixedSelections() {
        let target = MenuTarget()
        let action = #selector(MenuTarget.choose(_:))
        let shared = PhotoColorLabelMenu.makeMenu(selection: .shared("red"), target: target, action: action)
        #expect(shared.items.count == 8)
        #expect(shared.items.first(where: { ($0.representedObject as? String) == "red" })?.state == .on)
        #expect(shared.items.first(where: { $0.representedObject == nil })?.state == .off)

        let none = PhotoColorLabelMenu.makeMenu(selection: .shared(nil), target: target, action: action)
        #expect(none.items.first(where: { $0.representedObject == nil })?.state == .on)

        let mixed = PhotoColorLabelMenu.makeMenu(selection: .mixed, target: target, action: action)
        #expect(mixed.items.allSatisfy { $0.state == .off })
    }
}

@MainActor
private final class MenuTarget: NSObject {
    @objc func choose(_ sender: NSMenuItem) {}
}
