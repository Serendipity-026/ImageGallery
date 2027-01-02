//
//  SmartFolderTest.swift
//  ImageGalleryUITests
//
//  Flow 7 — 智能项目空态
//   - 验证: 没有智能项目时，侧边栏不渲染空分区
//
//  BaseUITestCase 子类
//

import XCTest

final class SmartFolderTest: BaseUITestCase, @unchecked Sendable {
    @MainActor
    func test_smartFoldersSection_isHiddenWhenEmpty() throws {
        let smartFoldersSection = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", TestCopy.string("sidebarSectionSmartFolders")))
            .firstMatch
        XCTAssertFalse(smartFoldersSection.exists,
                       "Sidebar should not render an empty smart-folders section")
    }
}
