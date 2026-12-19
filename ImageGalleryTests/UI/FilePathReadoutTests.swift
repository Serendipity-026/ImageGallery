import AppKit
import SwiftUI
import Testing
@testable import ImageGallery

@MainActor
struct FilePathReadoutTests {
    @Test func copiesOriginalPathWithoutWritingTheGeneralClipboard() {
        let clipboard = NSPasteboard.withUniqueName()
        defer { clipboard.releaseGlobally() }
        let path = "/图库/" + String(repeating: "摄影计划.第二版/2026 春季/", count: 6) + "原片 #1.最终版.heic"
        let readout = FilePathReadout(path: path, label: "路径", identifier: "test")
        readout.copy(to: clipboard)
        #expect(clipboard.string(forType: .string) == path)
    }
}
