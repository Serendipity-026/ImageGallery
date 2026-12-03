//
//  FilterState.swift
//  ImageGallery
//
//  工具栏筛选按钮的 5 维筛选配置
//  - folders / tags / shapes（多选 Set）
//  - minRating（单值 0-5；0 = 无筛选，1-5 = ≥N 星）
//
//  筛选语义：
//  - 维度内 OR（如 folder=[A,B] → A 或 B）
//  - 维度间 AND（folder A + tag #x + 横图 + ≥4 星 → 必须全部满足）
//
//  持久化：session-only，不写 UserDefaults / SwiftData
//  关闭 app 后清空——本次会话内保留
//
//  设计：struct + 值类型（与 SelectionState 同款模式）
//

import Foundation

nonisolated enum TagMatchMode: String, Codable, Sendable {
    case any, all
}

nonisolated enum DocumentFormat: String, CaseIterable, Codable, Sendable {
    case pdf, word, excel, powerpoint, markdown

    var title: String {
        switch self {
        case .pdf: "PDF"
        case .word: "Word"
        case .excel: "Excel"
        case .powerpoint: "PowerPoint"
        case .markdown: "Markdown"
        }
    }

    func matches(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        switch self {
        case .pdf: return ext == "pdf"
        case .word: return ["doc", "docx"].contains(ext)
        case .excel: return ["xls", "xlsx"].contains(ext)
        case .powerpoint: return ["ppt", "pptx"].contains(ext)
        case .markdown: return ["md", "markdown"].contains(ext)
        }
    }
}

nonisolated enum MaterialSizeRange: String, CaseIterable, Codable, Sendable {
    case under1MB, from1To10MB, from10To100MB, atLeast100MB

    func contains(_ bytes: Int64) -> Bool {
        guard bytes >= 0 else { return false }
        switch self {
        case .under1MB: return bytes < 1_000_000
        case .from1To10MB: return bytes >= 1_000_000 && bytes < 10_000_000
        case .from10To100MB: return bytes >= 10_000_000 && bytes < 100_000_000
        case .atLeast100MB: return bytes >= 100_000_000
        }
    }

    var title: String {
        switch self {
        case .under1MB: String(localized: "materialSizeUnder1MB", defaultValue: "小于 1 MB")
        case .from1To10MB: String(localized: "materialSize1To10MB", defaultValue: "1–10 MB")
        case .from10To100MB: String(localized: "materialSize10To100MB", defaultValue: "10–100 MB")
        case .atLeast100MB: String(localized: "materialSizeAtLeast100MB", defaultValue: "100 MB 及以上")
        }
    }
}

nonisolated struct FilterState: Equatable, Hashable, Codable, Sendable {
    var folders: Set<UUID> = []
    var tags: Set<UUID> = []
    var tagMatchMode: TagMatchMode = .any
    var shapes: Set<PhotoShape> = []
    /// 0 = 无评分筛选；1-5 = ≥N 星
    var minRating: Int = 0
    var unratedOnly: Bool = false
    var mediaKinds: Set<LibraryMediaKind> = []
    /// Single-selection compatibility for existing callers and older data.
    var mediaKind: LibraryMediaKind? {
        get { mediaKinds.count == 1 ? mediaKinds.first : nil }
        set { setMediaKind(newValue) }
    }
    /// Empty means any label; "none" selects assets without a label.
    var colorLabels: Set<String> = []
    var colorLabel: String? {
        get { colorLabels.count == 1 ? colorLabels.first : nil }
        set { colorLabels = newValue.map { [$0] } ?? [] }
    }
    var sizeRange: MaterialSizeRange? = nil
    var documentFormats: Set<DocumentFormat> = []
    var documentFormat: DocumentFormat? {
        get { documentFormats.count == 1 ? documentFormats.first : nil }
        set { documentFormats = newValue.map { [$0] } ?? [] }
    }
    /// Absolute, half-open interval. The UI converts selected calendar days to
    /// these bounds once, so a saved smart project has stable semantics.
    var importedFrom: Date? = nil
    var importedBefore: Date? = nil

    init(
        folders: Set<UUID> = [],
        tags: Set<UUID> = [],
        shapes: Set<PhotoShape> = [],
        minRating: Int = 0,
        mediaKind: LibraryMediaKind? = nil,
        colorLabel: String? = nil,
        sizeRange: MaterialSizeRange? = nil,
        documentFormat: DocumentFormat? = nil,
        importedFrom: Date? = nil,
        importedBefore: Date? = nil,
        tagMatchMode: TagMatchMode = .any,
        unratedOnly: Bool = false
    ) {
        self.folders = folders
        self.tags = tags
        self.tagMatchMode = tagMatchMode
        self.shapes = shapes
        self.minRating = unratedOnly ? 0 : minRating
        self.unratedOnly = unratedOnly
        self.mediaKinds = mediaKind.map { [$0] } ?? []
        self.colorLabels = colorLabel.map { [$0] } ?? []
        self.sizeRange = sizeRange
        self.documentFormats = documentFormat.map { [$0] } ?? []
        self.importedFrom = importedFrom
        self.importedBefore = importedBefore
    }

    static let empty = FilterState()

    /// Keep orphaned selections visible until the user explicitly removes them.
    func missingProjectIDs(available: Set<UUID>) -> [UUID] {
        folders.subtracting(available).sorted { $0.uuidString < $1.uuidString }
    }

    func missingTagIDs(available: Set<UUID>) -> [UUID] {
        tags.subtracting(available).sorted { $0.uuidString < $1.uuidString }
    }

    /// 任一维度非空
    var isActive: Bool {
        !folders.isEmpty || !tags.isEmpty || !shapes.isEmpty || minRating > 0 || unratedOnly || !mediaKinds.isEmpty || !colorLabels.isEmpty || sizeRange != nil || !documentFormats.isEmpty || importedFrom != nil || importedBefore != nil
    }

    /// chip 数 = 工具栏角标数
    /// rating 是单值所以 +0 或 +1
    var activeCount: Int {
        folders.count + tags.count + shapes.count + (minRating > 0 || unratedOnly ? 1 : 0) + mediaKinds.count + colorLabels.count + (sizeRange == nil ? 0 : 1) + documentFormats.count + (importedFrom == nil && importedBefore == nil ? 0 : 1)
    }

    /// 单 chip 维度枚举（用于 FilterPanelView 当前筛选区逐个移除）
    enum Dimension: Equatable, Hashable {
        case folder(UUID)
        case tag(UUID)
        case shape(PhotoShape)
        case rating  // 单值；× 直接清 0
        case mediaKind
        case mediaKindOption(LibraryMediaKind)
        case colorLabel
        case colorLabelOption(String)
        case sizeRange
        case documentFormat
        case documentFormatOption(DocumentFormat)
        case importDate
        case tagMatchMode
    }

    /// 反向删除单 chip
    mutating func remove(_ dim: Dimension) {
        switch dim {
        case .folder(let id): folders.remove(id)
        case .tag(let id): tags.remove(id)
        case .shape(let s): shapes.remove(s)
        case .rating: minRating = 0; unratedOnly = false
        case .mediaKind: setMediaKind(nil)
        case .mediaKindOption(let kind): setMediaKindOption(kind, selected: false)
        case .colorLabel: colorLabel = nil
        case .colorLabelOption(let color): colorLabels.remove(color)
        case .sizeRange: sizeRange = nil
        case .documentFormat: documentFormat = nil
        case .documentFormatOption(let format): documentFormats.remove(format)
        case .importDate: importedFrom = nil; importedBefore = nil
        case .tagMatchMode: tagMatchMode = .any
        // 未来 Dimension 加新 case 时保持 no-op 兜底。
        @unknown default: break
        }
    }

    mutating func setMediaKind(_ kind: LibraryMediaKind?) {
        mediaKinds = kind.map { [$0] } ?? []
        if kind != .document { documentFormat = nil }
    }

    mutating func setRatingFilter(minimum: Int) {
        minRating = max(0, min(5, minimum))
        unratedOnly = false
    }

    mutating func setUnratedOnly() {
        minRating = 0
        unratedOnly = true
    }

    mutating func setMediaKindOption(_ kind: LibraryMediaKind, selected: Bool) {
        if selected { mediaKinds.insert(kind) } else { mediaKinds.remove(kind) }
        if !mediaKinds.contains(.document) { documentFormat = nil }
    }

    mutating func setImportedFromDay(_ day: Date, calendar: Calendar = .current) {
        let start = calendar.startOfDay(for: day)
        importedFrom = start
        if let end = importedBefore, end <= start {
            importedBefore = calendar.date(byAdding: .day, value: 1, to: start)
        }
    }

    mutating func setImportedThroughDay(_ day: Date, calendar: Calendar = .current) {
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return }
        importedBefore = end
        if let from = importedFrom, from >= end { importedFrom = start }
    }

    func matchesImportDate(_ date: Date) -> Bool {
        if let importedFrom, date < importedFrom { return false }
        if let importedBefore, date >= importedBefore { return false }
        return true
    }

    var importDateDescription: String? {
        let format = Date.FormatStyle(date: .abbreviated, time: .omitted)
        let from = importedFrom.map { $0.formatted(format) }
        let through = importedBefore.map { $0.addingTimeInterval(-1).formatted(format) }
        switch (from, through) {
        case let (from?, through?): return "\(from) – \(through)"
        case let (from?, nil): return String(localized: "filterDateFrom", defaultValue: "从 ") + from
        case let (nil, through?): return String(localized: "filterDateThrough", defaultValue: "截至 ") + through
        case (nil, nil): return nil
        }
    }

    /// 清空全部
    mutating func removeAll() {
        self = .empty
    }

    private enum CodingKeys: String, CodingKey {
        case folders, tags, shapes, minRating, unratedOnly, mediaKind, mediaKinds, colorLabel, colorLabels, sizeRange, documentFormat, documentFormats, importedFrom, importedBefore, tagMatchMode
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        folders = try values.decodeIfPresent(Set<UUID>.self, forKey: .folders) ?? []
        tags = try values.decodeIfPresent(Set<UUID>.self, forKey: .tags) ?? []
        tagMatchMode = try values.decodeIfPresent(TagMatchMode.self, forKey: .tagMatchMode) ?? .any
        shapes = try values.decodeIfPresent(Set<PhotoShape>.self, forKey: .shapes) ?? []
        minRating = try values.decodeIfPresent(Int.self, forKey: .minRating) ?? 0
        unratedOnly = try values.decodeIfPresent(Bool.self, forKey: .unratedOnly) ?? false
        if unratedOnly { minRating = 0 }
        if let kinds = try values.decodeIfPresent(Set<LibraryMediaKind>.self, forKey: .mediaKinds) {
            mediaKinds = kinds
        } else if let kind = try values.decodeIfPresent(LibraryMediaKind.self, forKey: .mediaKind) {
            mediaKinds = [kind]
        } else { mediaKinds = [] }
        if let labels = try values.decodeIfPresent(Set<String>.self, forKey: .colorLabels) {
            colorLabels = labels
        } else if let label = try values.decodeIfPresent(String.self, forKey: .colorLabel) {
            colorLabels = [label]
        } else { colorLabels = [] }
        sizeRange = try values.decodeIfPresent(MaterialSizeRange.self, forKey: .sizeRange)
        if let formats = try values.decodeIfPresent(Set<DocumentFormat>.self, forKey: .documentFormats) {
            documentFormats = formats
        } else if let format = try values.decodeIfPresent(DocumentFormat.self, forKey: .documentFormat) {
            documentFormats = [format]
        } else { documentFormats = [] }
        importedFrom = try values.decodeIfPresent(Date.self, forKey: .importedFrom)
        importedBefore = try values.decodeIfPresent(Date.self, forKey: .importedBefore)
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(folders, forKey: .folders)
        try values.encode(tags, forKey: .tags)
        try values.encode(tagMatchMode, forKey: .tagMatchMode)
        try values.encode(shapes, forKey: .shapes)
        try values.encode(minRating, forKey: .minRating)
        try values.encode(unratedOnly, forKey: .unratedOnly)
        try values.encode(mediaKinds, forKey: .mediaKinds)
        try values.encode(colorLabels, forKey: .colorLabels)
        try values.encodeIfPresent(sizeRange, forKey: .sizeRange)
        try values.encode(documentFormats, forKey: .documentFormats)
        try values.encodeIfPresent(importedFrom, forKey: .importedFrom)
        try values.encodeIfPresent(importedBefore, forKey: .importedBefore)
    }
}
