//
//  PhotoSearch.swift
//  ImageGallery
//
//  Photo search matching and query token parsing.
//  Plain keywords match filename, note, folder name, and tag names. Prefix
//  tokens narrow matching by tag, folder, or rating, and all tokens are combined
//  with AND semantics.
//

import Foundation

/// Stateless photo search helper.
enum PhotoSearch {

    /// Separate recognized search conditions from words without changing the
    /// spelling or order of the remaining input. Invalid tokens stay as text.
    static func removingKeywords(from query: String) -> String {
        query.split(whereSeparator: \.isWhitespace).filter { raw in
            guard let token = parseToken(String(raw)) else { return false }
            if case .keyword = token { return false }
            return true
        }.joined(separator: " ")
    }

    static func removingConditions(from query: String) -> String {
        query.split(whereSeparator: \.isWhitespace).filter { raw in
            guard let token = parseToken(String(raw)) else { return true }
            if case .keyword = token { return true }
            return false
        }.joined(separator: " ")
    }

    /// Search token. Multiple tokens are combined with AND semantics.
    enum SearchToken: Equatable {
        /// 普通文本 — substring 匹配 filename/note/tag.name/folder.name
        case keyword(String)
        /// #标签名 — tag 子串匹配
        case tag(String)
        /// @文件夹名 — folder 子串匹配
        case folder(String)
        /// 评分比较 (>=, >, <=, <, =)
        case rating(Comparison, Int)
        case mediaKind(LibraryMediaKind)
        case colorLabel(String)
    }

    /// Rating comparison operator.
    enum Comparison: String {
        case ge = ">="
        case gt = ">"
        case le = "<="
        case lt = "<"
        case eq = "="
    }

    /// Parses a single query token.
    ///   输入可能:
    ///     - "#家庭" → .tag("家庭")
    ///     - "@旅行" → .folder("旅行")
    ///     - "rating:>=4" → .rating(.ge, 4)
    ///     - "rating:>4" → .rating(.gt, 4)
    ///     - "rating:4" → .rating(.eq, 4)
    ///     - "rating:4+" → .rating(.ge, 4) (alias for visual clarity, 跟 5 星符号对齐)
    ///     - "海滩" → .keyword("海滩")
    ///   解析失败 (e.g. "rating:abc") 返 nil。
    static func parseToken(_ raw: String) -> SearchToken? {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
        if trimmed.lowercased().hasPrefix("type:"), let kind = LibraryMediaKind(rawValue: String(trimmed.dropFirst(5))) {
            return .mediaKind(kind)
        }
        if trimmed.lowercased().hasPrefix("color:") {
            let value = String(trimmed.dropFirst(6)).lowercased()
            if ["none", "red", "orange", "yellow", "green", "blue", "pink", "purple"].contains(value) { return .colorLabel(value) }
        }
        // #标签
        if trimmed.hasPrefix("#") {
            let value = String(trimmed.dropFirst())
            return value.isEmpty ? nil : .tag(value)
        }
        // @文件夹
        if trimmed.hasPrefix("@") {
            let value = String(trimmed.dropFirst())
            return value.isEmpty ? nil : .folder(value)
        }
        // rating:>=4 / rating:>4 / rating:=4 / rating:<4 / rating:4+ / rating:4
        //   用 caseInsensitive 是为了兼容 "Rating:>=4" 用户输入大小写任意
        if trimmed.lowercased().hasPrefix("rating:") {
            return parseRatingToken(trimmed)
        }
        // 普通 keyword
        return .keyword(trimmed)
    }

    /// Parses a rating token such as `rating:>=4`, `rating:4`, or `rating:4+`.
    private static func parseRatingToken(_ raw: String) -> SearchToken? {
        // raw 形如 "rating:>=4" 提取 ":>=4" 部分
        guard let colonIdx = raw.firstIndex(of: ":") else { return nil }
        let value = String(raw[raw.index(after: colonIdx)...])
        // 比较符号解析
        if value.hasPrefix(">=") {
            let n = parseRatingNumber(String(value.dropFirst(2)))
            return n.map { .rating(.ge, $0) }
        }
        if value.hasPrefix(">") {
            let n = parseRatingNumber(String(value.dropFirst(1)))
            return n.map { .rating(.gt, $0) }
        }
        if value.hasPrefix("<=") {
            let n = parseRatingNumber(String(value.dropFirst(2)))
            return n.map { .rating(.le, $0) }
        }
        if value.hasPrefix("<") {
            let n = parseRatingNumber(String(value.dropFirst(1)))
            return n.map { .rating(.lt, $0) }
        }
        if value.hasPrefix("=") {
            let n = parseRatingNumber(String(value.dropFirst(1)))
            return n.map { .rating(.eq, $0) }
        }
        // rating:4+ → >=4 alias
        if value.hasSuffix("+") {
            let n = parseRatingNumber(String(value.dropLast(1)))
            return n.map { .rating(.ge, $0) }
        }
        // rating:4 → =4
        let n = parseRatingNumber(value)
        return n.map { .rating(.eq, $0) }
    }

    /// Parses a rating number in the 0...5 range.
    private static func parseRatingNumber(_ raw: String) -> Int? {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        guard let n = Int(trimmed), (0...5).contains(n) else { return nil }
        return n
    }

    /// Splits a full query into space-separated tokens.
    ///   "海滩 #家庭 rating:>=4" → [.keyword("海滩"), .tag("家庭"), .rating(.ge, 4)]
    ///   空格分隔: 中文 / 英文 / 数字都用空格 — Photos 真版搜索也用空格分隔多 keyword
    static func parseQuery(_ query: String) -> [SearchToken] {
        let parts = query.split(separator: " ", omittingEmptySubsequences: true)
            .map(String.init)
            .map { parseToken($0) }
            .compactMap { $0 }
        return parts
    }

    /// Only one ordinary keyword can use progressive narrowing. Prefix tokens
    /// such as `rating:4` may change meaning while being completed, so they
    /// deliberately continue to search the full current scope.
    static func canNarrowKeywordSearch(from previousQuery: String, to nextQuery: String) -> Bool {
        guard let previous = singleKeyword(in: previousQuery),
              let next = singleKeyword(in: nextQuery),
              next.count > previous.count else {
            return false
        }
        // Keep this exact rather than attempting a locale-folded prefix. A
        // missed reuse only costs a full scan; an unsound reuse could hide a
        // valid result.
        return next.hasPrefix(previous)
    }

    static func isSingleKeywordQuery(_ query: String) -> Bool {
        singleKeyword(in: query) != nil
    }

    private static func singleKeyword(in query: String) -> String? {
        let tokens = parseQuery(query)
        guard tokens.count == 1, case let .keyword(keyword) = tokens[0] else { return nil }
        return keyword
    }

    /// Returns whether a single token matches a photo.
    static func matches(
        _ photo: Photo,
        token: SearchToken,
        metadata: PhotoMetadataSnapshot? = nil,
        metadataSearchText: String? = nil,
        albumNames: [String] = []
    ) -> Bool {
        switch token {
        case .keyword(let q):
            // Keyword searches across filename, note, folder, and tags.
            if photo.filename.localizedCaseInsensitiveContains(q) { return true }
            if photo.note.localizedCaseInsensitiveContains(q) { return true }
            if let folder = photo.folder, folder.name.localizedCaseInsensitiveContains(q) {
                return true
            }
            if albumNames.contains(where: { $0.localizedCaseInsensitiveContains(q) }) {
                return true
            }
            if photo.tags.contains(where: { $0.name.localizedCaseInsensitiveContains(q) }) {
                return true
            }
            if (metadataSearchText ?? metadata?.searchableText)?
                .localizedCaseInsensitiveContains(q) == true { return true }
            return false
        case .tag(let name):
            return photo.tags.contains { $0.name.localizedCaseInsensitiveContains(name) }
        case .folder(let name):
            return (photo.folder?.name.localizedCaseInsensitiveContains(name) ?? false)
                || albumNames.contains { $0.localizedCaseInsensitiveContains(name) }
        case .mediaKind(let kind):
            return LibraryMediaKind.candidate(for: photo.fileURL) == kind
        case .colorLabel(let value):
            return value == "none" ? photo.colorLabel == nil : photo.colorLabel == value
        case .rating(let op, let n):
            switch op {
            case .ge: return photo.rating >= n
            case .gt: return photo.rating > n
            case .le: return photo.rating <= n
            case .lt: return photo.rating < n
            case .eq: return photo.rating == n
            }
        }
    }

    /// 判断 photo 是否匹配搜索词（大小写不敏感）。
    /// - 空 / 纯空白 query 返回 true（不应用 filter，等价于"全部显示"）
    /// - 多 token 全部 AND 叠加: e.g. "海滩 rating:>=4" → 既是"海滩" 又 ≥ 4 星
    static func matches(
        _ photo: Photo,
        query: String,
        metadata: PhotoMetadataSnapshot? = nil,
        metadataSearchText: String? = nil,
        albumNames: [String] = []
    ) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return true }
        let tokens = parseQuery(trimmed)
        guard !tokens.isEmpty else { return true }
        // 所有 token AND 叠加
        return tokens.allSatisfy {
            matches(
                photo,
                token: $0,
                metadata: metadata,
                metadataSearchText: metadataSearchText,
                albumNames: albumNames
            )
        }
    }

    /// 在 photos 集合中筛出匹配 query 的子集
    static func filter(
        _ photos: [Photo],
        query: String,
        metadataByPhotoID: [UUID: PhotoMetadataSnapshot] = [:],
        metadataSearchTextByPhotoID: [UUID: String] = [:],
        albumNamesByPhotoID: [UUID: [String]] = [:]
    ) -> [Photo] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return photos }
        let tokens = parseQuery(trimmed)
        guard !tokens.isEmpty else { return photos }

        return photos.filter { photo in
            let photoID = photo.id
            let searchText = metadataSearchTextByPhotoID[photoID]
            // A precomputed metadata search string is the fast path for the
            // V3 truth source. Only fall back to the model object for legacy
            // or partially migrated rows that have no cached text.
            let metadata = searchText == nil ? metadataByPhotoID[photoID] : nil
            return tokens.allSatisfy {
                matches(
                    photo,
                    token: $0,
                    metadata: metadata,
                    metadataSearchText: searchText,
                    albumNames: albumNamesByPhotoID[photoID] ?? []
                )
            }
        }
    }
}
