//
//  ExtensionAccessTests.swift
//  ImageGalleryTests
//
//  V6.166 (R-19 follow-up: bug-scan Gate 9): extension 跨 file private member 访问扫描
//   ARCHITECTURE 1.x.x P1 项 — 防下个抽 file 翻车 (跟 V6.150 ContentView+Sheets 漏 2 symbol
//   + V6.100 mainSplitPane 抽 file 风险 同 pattern)
//
//  风险背景:
//    Swift 5+ private = file-scoped (同 file 可见)
//    跨 file extension 看不到 target file 的 private member — 编译错误或访问降级
//    V6.150 / V6.160 已经踩过这坑 (ContentView+Sheets 漏 2 symbol, mainSplitPane 漏 callback)
//    自动化扫描防回归
//
//  扫描逻辑 (3 步):
//    1. 收集每个 swift file 的 top-level type (class / struct / enum / actor)
//    2. 对每个 extension XXX { ... } 块, 找 XXX 的定义 file
//    3. ext_file != target_file 时, 检查 ext_file 是否访问了 target_file 的 private member
//       (排除 ext_file 自身又定义同名 private 的合法模式, e.g. V6.100 mainSplitPane 重定义)
//
//  R-19 P0-1 范式 (@Suite + @Test + @testable import ImageGallery), 不需 @MainActor
//

import Testing
import Foundation

@Suite
struct ExtensionAccessTests {

    /// V6.166 (R-19 follow-up Gate 9): 扫所有跨 file extension, 0 访问 private member
    ///   静态扫描: 跟 V6.134 R-18 错误处理 audit 段同 pattern (1 段诊断 + 0 source 改 + 自动化)
    ///   0 violations = 当前安全; 1+ violations = 抽 file 时漏了 access control
    @Test
    func crossFileExtension_doesNotAccessPrivateMembers() throws {
        // 1) 找项目根 (test bundle 内 .swift file 索引)
        let projectRoot = findProjectRoot()
        let swiftFiles = try collectSwiftFiles(in: projectRoot)
        #expect(!swiftFiles.isEmpty, "should find swift files under project root")

        // 2) file → top-level type 映射
        var fileToType: [String: String] = [:]
        for file in swiftFiles {
            if let typeName = parseTopLevelType(in: file) {
                fileToType[file] = typeName
            }
        }

        // 3) 对每个 swift file 找它的 extension + target
        var violations: [(extFile: String, targetFile: String, target: String, member: String)] = []
        for extFile in swiftFiles {
            let extensions = parseExtensions(in: extFile)
            for target in extensions {
                guard let targetFile = fileToType.first(where: { $0.value == target })?.key,
                      targetFile != extFile else {
                    continue  // 同 file extension, 0 风险
                }
                // target_file 的 private member
                let privateMembers = parsePrivateMembers(in: targetFile)
                // ext_file 自身又定义同名 private (合法 V6.100 模式) — 排除
                let extOwnPrivate = parsePrivateMembers(in: extFile)
                let targetPrivateMinusOwn = privateMembers.subtracting(extOwnPrivate)
                // ext_file 访问 self.X (排除自身 def)
                let extOwnDefs = parseOwnDefinitions(in: extFile)
                let accessed = parseSelfAccess(in: extFile).subtracting(extOwnDefs)
                // 检查 violation
                for member in targetPrivateMinusOwn where accessed.contains(member) {
                    violations.append((extFile, targetFile, target, member))
                }
            }
        }

        // 4) 报告 + assert 0 violation
        if !violations.isEmpty {
            let report = violations.map { v in
                "\(v.extFile.lastPathComponent) extends \(v.target) (from \(v.targetFile.lastPathComponent)) accesses private member '\(v.member)'"
            }.joined(separator: "\n")
            Issue.record("V6.166 cross-file extension private-member violations:\n\(report)")
        }
        #expect(violations.isEmpty, "0 cross-file extension private-member violations expected")
    }

    /// V6.166: parseTopLevelType 单元测试 — 验证 file → type 映射准确
    @Test
    func parseTopLevelType_findsClassDefinition() throws {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("ExtensionAccessTests_\(UUID().uuidString)")
            .appendingPathExtension("swift")
        defer { try? FileManager.default.removeItem(at: tmp) }

        try """
        @MainActor
        @Observable
        final class ContentViewModel {
            var foo: Int = 0
        }
        """.write(to: tmp, atomically: true, encoding: .utf8)

        let typeName = parseTopLevelType(in: tmp)
        #expect(typeName == "ContentViewModel", "should parse class name with @MainActor @Observable prefix")
    }

    /// V6.166: parseExtensions 单元测试 — 验证 extension XXX { 提取
    @Test
    func parseExtensions_findsExtensionDeclaration() throws {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("ExtensionAccessTests_\(UUID().uuidString)")
            .appendingPathExtension("swift")
        defer { try? FileManager.default.removeItem(at: tmp) }

        try """
        extension ContentViewModel {
            func bar() { self.foo += 1 }
        }
        extension View {
            func baz() -> some View { self }
        }
        """.write(to: tmp, atomically: true, encoding: .utf8)

        let extensions = parseExtensions(in: tmp)
        #expect(extensions.contains("ContentViewModel"))
        #expect(extensions.contains("View"))
    }

    // MARK: - Helpers (V6.166 private, file-scoped)

    private func findProjectRoot() -> URL {
        // Bundle.main.bundleURL = .build/Build/Products/Debug/ImageGalleryTests.xctest
        // 向上找 .xcodeproj 同级目录 (项目根)
        let bundleURL = Bundle.main.bundleURL
        var url = bundleURL
        for _ in 0..<10 {
            let contents = (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)) ?? []
            if contents.contains(where: { $0.pathExtension == "xcodeproj" }) {
                return url
            }
            url.deleteLastPathComponent()
        }
        return bundleURL
    }

    private func collectSwiftFiles(in root: URL) throws -> [URL] {
        let fm = FileManager.default
        let enumerator = fm.enumerator(at: root, includingPropertiesForKeys: nil)
        var files: [URL] = []
        while let next = enumerator?.nextObject() as? URL {
            // 跳过 .build / DerivedData / node_modules / .git
            if next.lastPathComponent.hasPrefix(".") { continue }
            if next.pathExtension == "swift" {
                files.append(next)
            }
        }
        return files
    }

    private func parseTopLevelType(in file: URL) -> String? {
        guard let content = try? String(contentsOf: file) else { return nil }
        // Match: (public)? (final)? (@MainActor @Observable | @Observable | @MainActor)? (struct|class|enum|actor) XXX
        let pattern = #"(?:public\s+)?(?:final\s+)?(?:@MainActor\s+)?(?:@Observable\s+)?(?:struct|class|enum|actor)\s+(\w+)\s*[<\(:{]"#
        if let m = content.range(of: pattern, options: .regularExpression) {
            let matched = String(content[m])
            // 提取 type name
            if let nameMatch = matched.range(of: #"(struct|class|enum|actor)\s+(\w+)"#, options: .regularExpression) {
                let namePart = String(matched[nameMatch])
                let comps = namePart.split(separator: " ")
                return comps.count >= 2 ? String(comps[1]) : nil
            }
        }
        return nil
    }

    private func parseExtensions(in file: URL) -> [String] {
        guard let content = try? String(contentsOf: file) else { return [] }
        var results: [String] = []
        let pattern = #"extension\s+(\w+)\s*[\{<]"#
        if let regex = try? NSRegularExpression(pattern: pattern) {
            let range = NSRange(content.startIndex..., in: content)
            for m in regex.matches(in: content, range: range) {
                if let r = Range(m.range(at: 1), in: content) {
                    results.append(String(content[r]))
                }
            }
        }
        return results
    }

    private func parsePrivateMembers(in file: URL) -> Set<String> {
        guard let content = try? String(contentsOf: file) else { return [] }
        var members: Set<String> = []
        let pattern = #"\b(?:private|fileprivate)\s+(?:static\s+)?(?:let|var|func)\s+(\w+)"#
        if let regex = try? NSRegularExpression(pattern: pattern) {
            let range = NSRange(content.startIndex..., in: content)
            for m in regex.matches(in: content, range: range) {
                if let r = Range(m.range(at: 1), in: content) {
                    members.insert(String(content[r]))
                }
            }
        }
        return members
    }

    private func parseOwnDefinitions(in file: URL) -> Set<String> {
        guard let content = try? String(contentsOf: file) else { return [] }
        var defs: Set<String> = []
        let pattern = #"\b(?:let|var|func|init)\s+(\w+)"#
        if let regex = try? NSRegularExpression(pattern: pattern) {
            let range = NSRange(content.startIndex..., in: content)
            for m in regex.matches(in: content, range: range) {
                if let r = Range(m.range(at: 1), in: content) {
                    defs.insert(String(content[r]))
                }
            }
        }
        return defs
    }

    private func parseSelfAccess(in file: URL) -> Set<String> {
        guard let content = try? String(contentsOf: file) else { return [] }
        var accessed: Set<String> = []
        let pattern = #"self\.(\w+)"#
        if let regex = try? NSRegularExpression(pattern: pattern) {
            let range = NSRange(content.startIndex..., in: content)
            for m in regex.matches(in: content, range: range) {
                if let r = Range(m.range(at: 1), in: content) {
                    accessed.insert(String(content[r]))
                }
            }
        }
        return accessed
    }
}

private extension URL {
    var lastPathComponent: String { (self as NSURL).lastPathComponent ?? "" }
}
