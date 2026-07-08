//
//  PhotoSearch.swift
//  ImageGallery
//
//  V3.6.3：照片搜索匹配逻辑。
//  设计：enum + static func，跟 PhotoStats 同样模式（无状态/无依赖 → 易于测试）。
//
//  V3.6.3 修复：之前搜索只匹配 filename/note/tag.name，
//  没匹配 folder.name，导致"搜文件夹名"搜不到该文件夹下的图。
//
//  V6.445 (P1 polish, 2026-07-05): 搜索栏 token 化
//    之前: substring 匹配 (filename/note/tag.name/folder.name) — 单 key 搜索, 无法表达"评分 ≥ 4 + 标签 #家庭"
//    改: 解析搜索词成 SearchToken 数组, 多 token AND 叠加
//      - 普通文本: substring 匹配 (filename/note/tag.name/folder.name) — 跟 V3.6.3 行为一致 (默认 fallback)
//      - `#标签名`: tag 子串匹配 (例: `#家庭` 匹配标签"家庭")
//      - `@文件夹名`: folder 子串匹配 (例: `@旅行` 匹配文件夹"旅行")
//      - `rating:>=N` 或 `rating:>N`: 评分 ≥ N (例: `rating:>=4`)
//      - `rating:=N` 或 `rating:N`: 评分 = N
//      - `rating:<N`: 评分 < N
//      - `rating:N+`: 评分 ≥ N (alias, 跟 `>=` 等价, 跟 5 星符号对齐)
//    范式: enum + static func, 跟 V3.6.3 旧路径零行为冲突 — 无 token 走 fallback substring
//    跟 Photos.app 真版搜索不同的是 Photos 用 scope 切换 (Recents/All Photos), 我们用前缀 token 表达。
//
//  关联字段 (调用方):
//    - PhotoStats.filtered (Models/Stats/PhotoStats+Filter.swift:101) — 调 PhotoSearch.filter
//    - ContentView+Layout.swift `contentSearchField` — UI 入口
//    - Copy+Toolbar.swift:72-73 searchPlaceholder / searchHint — 文案
//

import Foundation

/// V3.6.3：照片搜索匹配逻辑。
enum PhotoSearch {

    /// V6.445 (P1 polish, 2026-07-05): 搜索 token 类型 — 多 token AND 叠加
    ///   跟 Photos.app 搜索 scope 不同: Photos 用 segment 切换, 我们用前缀 token 表达
    ///   优势: 搜索框只 1 个，token 在文本里组合。
    enum SearchToken: Equatable {
        /// 普通文本 — substring 匹配 filename/note/tag.name/folder.name
        case keyword(String)
        /// #标签名 — tag 子串匹配
        case tag(String)
        /// @文件夹名 — folder 子串匹配
        case folder(String)
        /// 评分比较 (>=, >, <=, <, =)
        case rating(Comparison, Int)
    }

    /// V6.445 (P1 polish, 2026-07-05): 评分比较类型 — 跟 SQL WHERE 风格对齐
    enum Comparison: String {
        case ge = ">="
        case gt = ">"
        case le = "<="
        case lt = "<"
        case eq = "="
    }

    /// V6.445 (P1 polish, 2026-07-05): 解析单个 token 字符串成 SearchToken
    ///   输入可能:
    ///     - "#家庭" → .tag("家庭")
    ///     - "@旅行" → .folder("旅行")
    ///     - "rating:>=4" → .rating(.ge, 4)
    ///     - "rating:>4" → .rating(.gt, 4)
    ///     - "rating:4" → .rating(.eq, 4)
    ///     - "rating:4+" → .rating(.ge, 4) (alias for visual clarity, 跟 5 星符号对齐)
    ///     - "海滩" → .keyword("海滩")
    ///   解析失败 (e.g. "rating:abc") 返 nil — caller 走 .keyword fallback 让 substring 也能 match (宽松策略)
    ///   跟 V3.6.3 旧路径兼容: 无前缀 token 全部走 .keyword, 行为一致
    static func parseToken(_ raw: String) -> SearchToken? {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }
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

    /// V6.445 (P1 polish, 2026-07-05): 解析 rating token 子函数 — 拆出避免 parseToken 太长
    ///   失败的 (e.g. "rating:abc") 返 nil 走 keyword fallback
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

    /// V6.445 (P1 polish, 2026-07-05): 解析 rating 数字 — 0-5 范围 (Photo.rating 是 0-5 Int16)
    private static func parseRatingNumber(_ raw: String) -> Int? {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        guard let n = Int(trimmed), (0...5).contains(n) else { return nil }
        return n
    }

    /// V6.445 (P1 polish, 2026-07-05): 把完整 query 拆成多个 token (空格分隔)
    ///   "海滩 #家庭 rating:>=4" → [.keyword("海滩"), .tag("家庭"), .rating(.ge, 4)]
    ///   空格分隔: 中文 / 英文 / 数字都用空格 — Photos 真版搜索也用空格分隔多 keyword
    static func parseQuery(_ query: String) -> [SearchToken] {
        let parts = query.split(separator: " ", omittingEmptySubsequences: true)
            .map(String.init)
            .map { parseToken($0) }
            .compactMap { $0 }
        return parts
    }

    /// V6.445 (P1 polish, 2026-07-05): 单 token 是否匹配 photo — 拆出方便单元测试
    ///   跟 V3.6.3 旧 matches 逻辑保持 100% 兼容 (keyword 走原来 4 字段 substring)
    static func matches(_ photo: Photo, token: SearchToken) -> Bool {
        switch token {
        case .keyword(let q):
            // V3.6.3 旧逻辑: filename / note / tag.name / folder.name 4 字段 substring
            if photo.filename.localizedCaseInsensitiveContains(q) { return true }
            if photo.note.localizedCaseInsensitiveContains(q) { return true }
            if let folder = photo.folder, folder.name.localizedCaseInsensitiveContains(q) {
                return true
            }
            if photo.tags.contains(where: { $0.name.localizedCaseInsensitiveContains(q) }) {
                return true
            }
            return false
        case .tag(let name):
            return photo.tags.contains { $0.name.localizedCaseInsensitiveContains(name) }
        case .folder(let name):
            guard let folder = photo.folder else { return false }
            return folder.name.localizedCaseInsensitiveContains(name)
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

    /// V3.6.3：判断 photo 是否匹配搜索词（大小写不敏感）
    /// V6.445 升级: 拆 query 成多 token, 所有 token 都匹配 (AND) 才算 match
    /// - 空 / 纯空白 query 返回 true（不应用 filter，等价于"全部显示"）
    /// - 无 token 走 V3.6.3 单 keyword 子串匹配 (行为兼容)
    /// - 多 token 全部 AND 叠加: e.g. "海滩 rating:>=4" → 既是"海滩" 又 ≥ 4 星
    static func matches(_ photo: Photo, query: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return true }
        let tokens = parseQuery(trimmed)
        // V6.445 防御: 解析后空 tokens (e.g. 全是空白) 走 fallback
        guard !tokens.isEmpty else { return true }
        // 所有 token AND 叠加
        return tokens.allSatisfy { matches(photo, token: $0) }
    }

    /// 在 photos 集合中筛出匹配 query 的子集
    static func filter(_ photos: [Photo], query: String) -> [Photo] {
        photos.filter { matches($0, query: query) }
    }
}
