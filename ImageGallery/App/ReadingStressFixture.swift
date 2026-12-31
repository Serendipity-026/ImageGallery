#if DEBUG
import CoreGraphics
import Foundation

/// Fixed-size fixtures generated only under the validated UI-test storage root.
nonisolated enum ReadingStressFixture {
    static func write(in directory: URL) throws -> [URL] {
        let pdf = directory.appendingPathComponent("book.pdf")
        let markdown = directory.appendingPathComponent("notes.md")
        var text = "# 长文开头\n\n[跳到中段](#middle)\n\n"
        for index in 1...12_000 {
            if index == 6000 { text += "## Middle\n\n" }
            text += "第 \(index) 段，核对长文档的阅读位置、**强调文字**、文件切换与返回。\n\n"
        }
        text += "## 长文结尾"
        try Data(text.utf8).write(to: markdown)
        var box = CGRect(x: 0, y: 0, width: 600, height: 840)
        guard let context = CGContext(pdf as CFURL, mediaBox: &box, nil) else { throw CocoaError(.fileWriteUnknown) }
        for page in 1...512 {
            context.beginPDFPage(nil)
            if page == 1 || page.isMultiple(of: 32) {
                try autoreleasepool { try drawScan(page, in: context, box: box) }
            } else {
                context.setFillColor(gray: 0.25, alpha: 1)
                for line in 0..<60 {
                    context.fill(CGRect(x: 42, y: 46 + line * 12, width: 300 + (page + line) % 200, height: 4))
                }
            }
            context.endPDFPage()
        }
        context.closePDF()
        let bytes = try [pdf, markdown].map { try $0.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0 }
        let token = directory.deletingLastPathComponent().lastPathComponent
        let center = DistributedNotificationCenter.default()
        center.addObserver(forName: Notification.Name("ImageGallery.UITest.ReadMemory"), object: token, queue: .main) { _ in
            var info = rusage_info_v4()
            let result = withUnsafeMutablePointer(to: &info) {
                $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                    proc_pid_rusage(getpid(), RUSAGE_INFO_V4, $0)
                }
            }
            guard result == 0 else { return }
            let sample = "footprint=\(info.ri_phys_footprint) peak=\(info.ri_lifetime_max_phys_footprint) bytes=\(bytes)"
            DistributedNotificationCenter.default().postNotificationName(
                Notification.Name("ImageGallery.UITest.Memory.\(token)"), object: sample, userInfo: nil, deliverImmediately: true)
        }
        return [pdf, markdown]
    }

    private static func drawScan(_ page: Int, in pdf: CGContext, box: CGRect) throws {
        guard let bitmap = CGContext(data: nil, width: 1800, height: 2520, bitsPerComponent: 8,
                                     bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0),
              let data = bitmap.data else { throw CocoaError(.fileWriteUnknown) }
        // A noisy gray paper texture with rows of ink, no embedded text layer.
        for y in 0..<bitmap.height {
            let row = data.advanced(by: y * bitmap.bytesPerRow)
            memset(row, Int32(235 + (y + page) % 20), bitmap.width)
            if y % 4 == 0 { arc4random_buf(row, bitmap.width) }
        }
        bitmap.setFillColor(gray: 0.1, alpha: 1)
        for line in 0..<64 {
            bitmap.fill(CGRect(x: 120, y: 100 + line * 36, width: 1100 + (page + line * 31) % 430, height: 12))
        }
        guard let image = bitmap.makeImage() else { throw CocoaError(.fileWriteUnknown) }
        pdf.draw(image, in: box)
    }
}
#endif
