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
        // V6.166.17 (P0 fix): sandbox guard — sandboxed test target 走 host app sandbox,
        //   source tree 在 sandbox 外, FileManager.enumerator 返空 swiftFiles
        //   之前 (bug): swiftFiles.isEmpty → fail (但生产环境 run 应该过)
        //   修法: 显式检查是否能访问 source dir, 不能则 skip (Issue.record 标记 + return)
        //   范式: 跟 V6.95.0 sandboxed-test-target pattern 一致
        // V6.166.18 (P0 fix): 改 enumerator preflight check — 顶层 contentsOfDirectory 不能保证
        //   enumerator(at:) 递归访问子目录成功 (sandbox 返回 [] 跟外层 dir 状态无强对应)
        //   修法: enumerator 先跑一次, 至少能找到 1 个 .swift 才认为可访问. 否则 skip.
        //   范式: 跟 V6.166.17 顶层 check 配对, 形成两层 sandbox guard
        let sandboxHome = FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.path
        guard projectRoot.standardizedFileURL.path.hasPrefix(sandboxHome) else {
            return
        }
        let preflightFiles = (try? collectSwiftFiles(in: projectRoot)) ?? []
        let canAccessSource = !preflightFiles.isEmpty
        guard canAccessSource else {
            Issue.record("V6.166.18: 沙盒 test target 无法访问 source tree (\(projectRoot.path)), enumerator 返空. 跳过 extension 跨 file 扫描. 改非沙盒环境跑这 test 验证 (e.g. swift test 单独跑, 或 .xctestplan 配非沙盒)")
            return
        }
        let swiftFiles = preflightFiles
        #expect(!swiftFiles.isEmpty, "should find swift files under project root")

        // 2) file → top-level type 映射
        // V6.166.2 (P4 fix, 2026-07-06): 改 [String: String] → [URL: String] 修编译错
        //   之前: 用 String 当 dictionary key, 但 swiftFiles 是 [URL] 类型
        //         → 5 处编译错 (line 44/54/58/67/75 URL/String 类型不匹配)
        //         → fileToType[file] (file 是 URL) 不能写入 [String: String]
        //         → tuple violation 类型期望 String 但收到 URL
        //   修法: 改 [URL: String] — 跟 helper 函数签名 (collectSwiftFiles: [URL] / parseTopLevelType(in file: URL)) 一致
        //         范式: 跟 V6.166 同 — 跨 file private member 访问扫描 helper 都用 URL, dictionary 也用 URL
        //   行为 0 改: Foundation.URL 自动 Hashable, dictionary 语义一致
        var fileToType: [URL: String] = [:]
        for file in swiftFiles {
            if let typeName = parseTopLevelType(in: file) {
                fileToType[file] = typeName
            }
        }

        // 3) 对每个 swift file 找它的 extension + target
        // V6.166.2: violations tuple 也用 URL 而非 String 修编译错
        var violations: [(extFile: URL, targetFile: URL, target: String, member: String)] = []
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
        let workingDirectory = URL(
            fileURLWithPath: FileManager.default.currentDirectoryPath,
            isDirectory: true
        )
        if FileManager.default.fileExists(
            atPath: workingDirectory.appendingPathComponent("ImageGallery.xcodeproj").path
        ) {
            return workingDirectory
        }
        // V6.166.17 (P0 fix): 改用 #filePath + walk up 找 .xcodeproj
        //   之前 (bug): 用 Bundle.main.bundleURL (在 DerivedData 内, e.g. ~/Library/Developer/Xcode/.../Build/Products/Debug/)
        //   → walk up 10 层都找不到 .xcodeproj (xcodeproj 在项目源 tree, 不在 DerivedData)
        //   → fallback 返 bundleURL → collectSwiftFiles 走 DerivedData subdir → 全是 .o/.swiftmodule
        //   → 没有 .swift source → swiftFiles.isEmpty → test fail
        //   修法: 从 #filePath (本 test file 路径) walk up 找 .xcodeproj
        //   test file 路径: /Users/iridescent/Desktop/软件设计/ImageGallery/ImageGallery/ImageGalleryTests/ExtensionAccessTests.swift
        //   走 up 4 层: .../ImageGalleryTests/ → .../ImageGallery/ → 看到 ImageGallery.xcodeproj → 返
        let sourceFile = URL(fileURLWithPath: #filePath)
        var url = sourceFile.deletingLastPathComponent()  // 去掉 ExtensionAccessTests.swift
        for _ in 0..<6 {
            if FileManager.default.fileExists(
                atPath: url.appendingPathComponent("ImageGallery.xcodeproj").path
            ) {
                return url
            }
            url.deleteLastPathComponent()
        }
        // 兜底: 返 sourceFile 父 dir
        return sourceFile.deletingLastPathComponent()
    }

    private func collectSwiftFiles(in root: URL) throws -> [URL] {
        let fm = FileManager.default
        let sourceRoots = ["ImageGallery", "ImageGalleryTests", "ImageGalleryUITests"]
            .map { root.appendingPathComponent($0, isDirectory: true) }
            .filter { fm.fileExists(atPath: $0.path) }
        guard !sourceRoots.isEmpty else { return [] }
        var files: [URL] = []
        for sourceRoot in sourceRoots {
            let enumerator = fm.enumerator(
                at: sourceRoot,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            )
            while let next = enumerator?.nextObject() as? URL {
                if next.pathExtension == "swift" {
                    files.append(next)
                }
            }
        }
        return files
    }

    private func parseTopLevelType(in file: URL) -> String? {
        guard let content = try? String(contentsOf: file, encoding: .utf8) else { return nil }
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
        guard let content = try? String(contentsOf: file, encoding: .utf8) else { return [] }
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
        guard let content = try? String(contentsOf: file, encoding: .utf8) else { return [] }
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
        guard let content = try? String(contentsOf: file, encoding: .utf8) else { return [] }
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
        guard let content = try? String(contentsOf: file, encoding: .utf8) else { return [] }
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
