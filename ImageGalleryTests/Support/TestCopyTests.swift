//
//  TestCopyTests.swift
//  ImageGallery
//
//  Checks that the generated test string catalogue loads from the unit-test
//  bundle and resolves the active language, including formatted templates and
//  the macOS system-menu table.
//

import Testing

struct TestCopyTests {
    @Test func resolvesLocalizedValuesInEveryLanguage() {
        #expect(TestCopy.string("sidebarAll", language: .en) == "All")
        #expect(TestCopy.string("sidebarAll", language: .zhHans) != "All")
        #expect(TestCopy.string("colorLabelRed", language: .en) == "Red")
        #expect(TestCopy.string("emptyNoTags", language: .en) == "No tags yet")
    }

    @Test func formatsTemplatesWithTheSelectedLocale() {
        #expect(TestCopy.format("selectedCount", language: .en, 3) == "3 selected")
        #expect(TestCopy.format("selectedCount", language: .zhHans, 3) != "3 selected")
        #expect(TestCopy.format("a11yViewerPDFPagePosition", language: .en, 2, 5) == "Page 2 of 5")
    }

    @Test func systemMenuTitlesCoverEveryCase() {
        for entry in TestSystemCopy.allCases {
            for language in TestLanguage.allCases {
                #expect(!entry.text(in: language).isEmpty)
            }
        }
        #expect(TestSystemCopy.fileMenu.text(in: .en) == "File")
        #expect(TestSystemCopy.settingsMenuItem.text(in: .en) == "Settings…")
        #expect(TestSystemCopy.settingsMenuItem.text(in: .zhHans) != "Settings…")
    }
}
