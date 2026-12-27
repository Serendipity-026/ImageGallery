// Run with symbol-inventory.sh. Parse source without evaluating app code.
import Foundation
import AppKit
import SwiftParser
import SwiftSyntax

let root = "ImageGallery"
let output = CommandLine.arguments[1]
let keys = Set(["systemImage", "systemName", "systemSymbolName", "icon", "symbol"])
let properties = Set(["icon", "iconName", "outcomeIcon", "symbol", "symbolName",
                      "coverSymbol", "mediaSymbol", "toolbarSymbolName", "_defaultIconName"])
let styles = Set(["font", "fontWeight", "frame", "imageScale", "scaleEffect", "symbolRenderingMode",
                  "photosToolbarSymbol", "photosToolbarClusterControl", "photosToolbarTextControl",
                  "rotationEffect", "offset", "labelStyle", "controlSize", "toolbarCountBadge",
                  "photosToolbarButtonControl", "photosToolbarMenuControl", "activeToolMark"])
let accessibility = Set(["accessibilityLabel", "accessibilityValue", "accessibilityIdentifier",
                         "accessibilityHidden", "help", "accessibilityHint", "accessibilityAddTraits"])

func compact(_ node: some SyntaxProtocol) -> String {
    node.trimmedDescription.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
}

func scope(_ path: String, _ expression: String = "") -> String {
    if path.hasSuffix("/PhotoViewerFilmstripView.swift") || expression == #""rectangle.bottomthird.inset.filled""# { return "胶片带关闭" }
    if path.contains("/DesignGallery/") { return "展示" }
    if path.contains("+Preview") { return "预览" }
    if path.hasSuffix("/NativePhotosToolbarZoomControls.swift") { return "未见接线" }
    return "应用源码"
}

let tokenSource = try String(contentsOfFile: root + "/UI/DesignTokens/IconNames.swift", encoding: .utf8)
let tokens = Dictionary(uniqueKeysWithValues: tokenSource.matches(of: /static let (\w+)\s*=\s*"([^"]+)"/)
    .map { (String($0.1), String($0.2)) })

// Only inspect literals and IconNames references inside symbol expressions.
func names(_ expression: String) -> [String] {
    let literals = expression.matches(of: /"([a-z0-9.]+)"/).map { String($0.1) }
    let refs = expression.matches(of: /IconNames\.(\w+)/).compactMap { match -> String? in
        // Resolver branches are recorded once at their definition below.
        if expression[match.range.upperBound...].first == "(" { return nil }
        guard let value = tokens[String(match.1)] else { fatalError("Unknown token: " + String(match.1)) }
        return value
    }
    return Set(literals + refs).sorted()
}

final class Inventory: SyntaxVisitor {
    var path = ""
    var location: SourceLocationConverter!
    var sites = [[String]]()
    var sources = [[String]]()
    var symbols = [String: Set<String>]()

    func anchor(_ node: some SyntaxProtocol) -> String {
        path + ":" + String(location.location(for: node.positionAfterSkippingLeadingTrivia).line)
    }

    func record(_ node: some SyntaxProtocol, kind: String, expression: String) {
        for name in names(expression) {
            let area = path.hasSuffix("/SortOption.swift") ? "排序备用" : scope(path, expression)
            sources.append([area, anchor(node), kind, name])
            symbols[name, default: []].insert(anchor(node))
        }
    }

    override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
        for binding in node.bindings {
            let name = compact(binding.pattern)
            if properties.contains(name) || path.hasSuffix("/IconNames.swift")
                || (binding.typeAnnotation?.type.trimmedDescription == "String"
                    && ["Icon", "Symbol", "IconName", "SymbolName"].contains(where: name.hasSuffix)) {
                record(binding, kind: name, expression: compact(binding))
            }
        }
        return .visitChildren
    }

    override func visit(_ node: EnumCaseElementSyntax) -> SyntaxVisitorContinueKind {
        if path.hasSuffix("/SmartFolder.swift"), let raw = node.rawValue {
            record(node, kind: "SmartFolderIcon", expression: compact(raw.value))
        }
        return .visitChildren
    }

    override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
        if node.name.text == "mediaIcon" { record(node, kind: "mediaIcon", expression: compact(node)) }
        if path.hasSuffix("/IconNames.swift"), let body = node.body {
            record(node, kind: node.name.text, expression: compact(body))
        }
        return .visitChildren
    }

    override func visit(_ node: FunctionParameterSyntax) -> SyntaxVisitorContinueKind {
        if node.firstName.text == "icon", let value = node.defaultValue {
            record(node, kind: "icon default", expression: compact(value.value))
        }
        return .visitChildren
    }

    override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
        for arg in node.arguments {
            guard let key = arg.label?.text, keys.contains(key) else { continue }
            let raw = compact(arg.expression)
            let call = compact(node.calledExpression)
            var context = ""
            var chain = [String]()
            var ax = [String]()
            var titles = [String]()
            var parent: Syntax? = Syntax(node)
            var hasOwner = false
            while let current = parent {
                if let fn = current.as(FunctionDeclSyntax.self) { context = fn.name.text; break }
                if let decl = current.as(PatternBindingSyntax.self) { context = compact(decl.pattern); break }
                if let getter = current.as(AccessorDeclSyntax.self) { context = getter.accessorSpecifier.text; break }
                if let outer = current.as(FunctionCallExprSyntax.self) {
                    let method = outer.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
                        ?? outer.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text ?? ""
                    if styles.contains(method) || accessibility.contains(method) {
                        let modifier = method + "(" + compact(outer.arguments) + ")"
                        if styles.contains(method) { chain.append(modifier) } else { ax.append(modifier) }
                    }
                    if outer.id == node.id || ["Button", "Menu", "Label", "Toggle", "Link"].contains(method) {
                        if hasOwner { break }
                        hasOwner = ["Button", "Menu", "Toggle", "Link"].contains(method)
                        for field in outer.arguments {
                            let label = field.label?.text ?? ""
                            if ["label", "title", "accessibilityLabel", "accessibilityIdentifier"].contains(label)
                                || (label.isEmpty && !["Image", "NSImage"].contains(method)) {
                                let title = compact(field.expression)
                                if title.count < 150 { titles.append(title) }
                            }
                        }
                    }
                }
                parent = current.parent
            }
            let values = names(raw)
            record(arg, kind: key, expression: raw)
            sites.append([scope(path, raw), anchor(arg), context, call, key, raw, values.joined(separator: " | "),
                          titles.joined(separator: " | "), chain.joined(separator: " → "), ax.joined(separator: " → ")])
        }
        return .visitChildren
    }
}

func save(_ filename: String, _ header: [String], _ rows: [[String]]) throws {
    let text = ([header] + rows).map { row in
        row.map { $0.isEmpty ? "—" : $0 }.joined(separator: "\t")
    }.joined(separator: "\n") + "\n"
    try text.write(toFile: output + "/" + filename + ".tsv", atomically: true, encoding: .utf8)
}

let scan = Inventory(viewMode: .sourceAccurate)
let paths = try FileManager.default.subpathsOfDirectory(atPath: root).filter { $0.hasSuffix(".swift") }.sorted()
for file in paths {
    scan.path = root + "/" + file
    let tree = Parser.parse(source: try String(contentsOfFile: scan.path, encoding: .utf8))
    guard !tree.hasError else { fatalError("Parse failed: " + scan.path) }
    scan.location = SourceLocationConverter(fileName: scan.path, tree: tree)
    scan.walk(tree)
}
try save("sites", ["范围","源码行","局部声明","调用","参数","传入表达式","就地可解","标题线索","修饰链","辅助功能及帮助线索"], scan.sites)
try save("sources", ["范围","源码行","来源","符号"], scan.sources)
let checks = scan.symbols.keys.sorted().map { name -> [String] in
    let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: 14, weight: .regular))
    let size = image.map { String(format: "%.2f × %.2f", locale: Locale(identifier: "en_US_POSIX"), $0.size.width, $0.size.height) } ?? "不可用"
    let aliases = tokens.filter { $0.value == name }.keys.sorted().joined(separator: " | ")
    return [name, aliases, size, String(scan.symbols[name]!.count)]
}
try save("symbols", ["符号", "IconNames", "14 pt regular 图像尺寸（pt）", "来源行数"], checks)
let missing = checks.filter { $0[2] == "不可用" }.map { $0[0] }
if !missing.isEmpty {
    print("Unavailable on this host:", missing.joined(separator: ", "))
    exit(1)
}
print("\(paths.count) files, \(scan.sites.count) sites, \(scan.sources.count) sources, \(checks.count) names")
