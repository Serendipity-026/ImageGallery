//
//  SmartFolderTest.swift
//  ImageGalleryUITests
//
//  Flow 7 — 智能文件夹空态
//   - 验证: 没有智能文件夹时，侧边栏不渲染空分区
//
//  BaseUITestCase 子类
//

import XCTest

final class SmartFolderTest: BaseUITestCase {
    func test_smartFoldersSection_isHiddenWhenEmpty() throws {
        let smartFoldersSection = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label == %@", "智能文件夹"))
            .firstMatch
        XCTAssertFalse(smartFoldersSection.exists,
                       "Sidebar should not render an empty smart-folders section")
    }
}
