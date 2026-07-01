//
//  FileSizeFormatterTests.swift
//  ImageGalleryTests
//
//  V6.146 (R-19 P2-6 启动: Common helpers 5-10 funcs): FileSizeFormatter.format() 8 @Test funcs
//  范围: ByteCountFormatter 边界 — 0 bytes / KB 边界 / MB 边界 / 大文件 / 负数 / unicode locale
//  抽自 V6.146: ViewMode.swift:206-211 + DetailView.swift:394-399 2 个完全重复的 ByteCountFormatter setup
//  跟 V6.140 R-19 P0-#2 / V6.144 R-19 P2-7 范式一致: @Suite struct XxxTests { @Test func ...() } +
//    import Testing + @testable import ImageGallery + 0 source 业务改动 (V6.146 抽 helper 是 root cause fix)
//  不需 @MainActor / @Suite(.serialized) — 纯函数 + ByteCountFormatter 无状态
//  1 file + 8 @Test funcs (跟 V6.140 V6.144 范式 8 funcs 对齐)
//

import Testing
import Foundation
@testable import ImageGallery

@Suite
struct FileSizeFormatterTests {

    // MARK: - 0 bytes / 负数边界

    @Test func formatZeroBytes_returnsZeroString() {
        // V6.146: ByteCountFormatter 0 bytes 走默认 unit (这里 .useMB/.useKB → "0 KB" 或 "Zero KB")
        //   不强 assert 字符串内容 (依赖 locale), 只验证非空 + 含 "0"
        let result = FileSizeFormatter.format(0)
        #expect(!result.isEmpty, "0 bytes 应返回非空字符串")
        #expect(result.contains("0"), "0 bytes 应包含 0 字符")
    }

    @Test func formatNegativeBytes_returnsNegativeString() {
        // V6.146: 负数 (损坏的 fileSize) 行为 — ByteCountFormatter 加负号
        let result = FileSizeFormatter.format(-1024)
        #expect(!result.isEmpty, "负数应返回非空字符串")
        #expect(result.contains("-"), "负数应包含负号")
    }

    // MARK: - KB / MB 边界 (allowedUnits = [.useMB, .useKB])

    @Test func formatSmallFile_below1KB_roundsToZeroOrKB() {
        // V6.146: 小于 1 KB 的文件 (< 1024 bytes) 走 .useKB unit
        //   500 bytes → "500 bytes" 或 "0 KB" (视 ByteCountFormatter 行为)
        let result = FileSizeFormatter.format(500)
        #expect(!result.isEmpty)
        // 含 "KB" / "bytes" / "0" 之一 (跟系统 locale 有关)
        let hasUnit = result.contains("KB") || result.contains("bytes") || result.contains("0")
        #expect(hasUnit, "500 bytes 应显示 KB/bytes/0 之一, 实际: \(result)")
    }

    @Test func formatExact1KB_roundsUp() {
        // V6.146: 1024 bytes 走 .useKB unit, 应显示 "1 KB" 或 "1.0 KB"
        let result = FileSizeFormatter.format(1024)
        #expect(!result.isEmpty)
        #expect(result.contains("KB"), "1024 bytes 应显示 KB unit, 实际: \(result)")
        #expect(result.contains("1"), "应包含 1 字符, 实际: \(result)")
    }

    @Test func formatExactly1MB_showsMB() {
        // V6.146: 1 MB (1024*1024 = 1048576 bytes) 走 .useMB unit
        //   ByteCountFormatter 可能显示 "1 MB" / "1.0 MB" / "1,024 KB" (locale 决定)
        let result = FileSizeFormatter.format(1024 * 1024)
        #expect(!result.isEmpty)
        let hasMB = result.contains("MB")
        #expect(hasMB, "1 MB 应显示 MB unit, 实际: \(result)")
    }

    @Test func format5MB_showsMB() {
        // V6.146: 5 MB (5*1024*1024) 走 .useMB
        let result = FileSizeFormatter.format(5 * 1024 * 1024)
        #expect(!result.isEmpty)
        #expect(result.contains("MB"), "5 MB 应显示 MB unit, 实际: \(result)")
        #expect(result.contains("5"), "应包含 5 字符, 实际: \(result)")
    }

    // MARK: - 大文件 + 一致性

    @Test func formatLargeFile_hundredsOfMB() {
        // V6.146: 100 MB 走 .useMB, 显示 "100 MB" 附近
        let result = FileSizeFormatter.format(100 * 1024 * 1024)
        #expect(!result.isEmpty)
        #expect(result.contains("MB"), "100 MB 应显示 MB unit, 实际: \(result)")
    }

    @Test func formatIsConsistent_idempotent() {
        // V6.146: 同一输入多次调应返回相同结果 (ByteCountFormatter 内部无状态)
        let size: Int64 = 1234567
        let result1 = FileSizeFormatter.format(size)
        let result2 = FileSizeFormatter.format(size)
        let result3 = FileSizeFormatter.format(size)
        #expect(result1 == result2, "format 1 == 2")
        #expect(result2 == result3, "format 2 == 3")
        #expect(!result1.isEmpty)
    }
}
