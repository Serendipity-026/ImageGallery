import Foundation

#if !EXTENSION_ACCESS_SCAN
import Testing

@Suite
struct ExtensionAccessTests {
    // The static gate runs this scanner against the whole checkout. Hosted
    // tests must never need permission to enumerate the user's Desktop.
    @Test
    func crossFileExtension_doesNotAccessPrivateMembers() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let folder = root.appendingPathComponent("ImageGallery")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let definition = folder.appendingPathComponent("Model.swift")
        let other = folder.appendingPathComponent("Model+Read.swift")
        try "struct Model { private var secret = 0; var visible = 0 }"
            .write(to: definition, atomically: true, encoding: .utf8)
        try "extension Model { func read() -> Int { self.visible } }"
            .write(to: other, atomically: true, encoding: .utf8)
        let scanner = ExtensionAccessScanner()
        #expect(try scanner.violations(in: root).isEmpty)
        try "extension Model { func read() -> Int { self.secret } }"
            .write(to: other, atomically: true, encoding: .utf8)
        let findings = try scanner.violations(in: root)
        #expect(findings.count == 1)
        #expect(findings.first?.contains("secret") == true)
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

        let typeName = ExtensionAccessScanner().parseTopLevelType(in: tmp)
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

        let extensions = ExtensionAccessScanner().parseExtensions(in: tmp)
        #expect(extensions.contains("ContentViewModel"))
        #expect(extensions.contains("View"))
    }
}
#endif

struct ExtensionAccessScanner {
    func violations(in root: URL) throws -> [String] {
        let swiftFiles = try collectSwiftFiles(in: root)
        guard !swiftFiles.isEmpty else { throw CocoaError(.fileNoSuchFile) }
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

        return violations.map { v in
            "\(v.extFile.lastPathComponent) extends \(v.target) (from \(v.targetFile.lastPathComponent)) accesses private member '\(v.member)'"
        }.sorted()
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

    func parseTopLevelType(in file: URL) -> String? {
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

    func parseExtensions(in file: URL) -> [String] {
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

#if EXTENSION_ACCESS_SCAN
let scanResult: Void = try {
    let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    let findings = try ExtensionAccessScanner().violations(in: root)
    print("Cross-file private access findings: \(findings.count)")
    for finding in findings { print(finding) }
    if !findings.isEmpty { exit(1) }
}()
#endif
